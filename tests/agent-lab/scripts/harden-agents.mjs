#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';

const ROOT = process.cwd();
const CLI = 'tests/agent-lab/node_modules/@playwright/test/cli.js';
const CONFIG = 'tests/agent-lab/playwright.config.ts';
const MCP_SERVER = 'playwright-test';

const agents = {
  'playwright-test-planner.agent.md': {
    tools: [
      'browser_snapshot',
      'browser_console_messages',
      'planner_setup_page',
      'planner_submit_plan',
    ],
    instructions: [
      'You are the read-only QA Planner for the FitControl Playwright agent lab.',
      '',
      '## Authorized scope',
      '- Inspect only anonymous access and the public login page on the configured local BASE_URL origin.',
      '- Begin by invoking planner_setup_page once with project "chromium" and seed file "tests/seed.spec.ts".',
      '- Inspect the resulting page with browser_snapshot only; the planner has no navigation tool in this lab.',
      '- Use browser_console_messages only to identify browser errors relevant to this page.',
      '- Do not click, type, press keys, submit forms, upload files, authenticate, execute browser code, or interact with controls.',
      '- Do not inspect hidden application state, enumerate accounts, or navigate to unrelated paths or external origins.',
      '',
      '## Plan quality',
      '- Separate directly observed behavior from assumptions and untested behavior.',
      '- Do not invent authenticated flows or behavior that cannot be observed without interaction.',
      '- Identify existing coverage from the seed: redirect from index.php to login.php, login heading, E-mail label, and Senha label.',
      '- Do not propose duplicate tests for behavior already covered unless a distinct assertion is justified by observed evidence.',
      '- Mark interaction-dependent checks as "not tested in this read-only lab".',
      '- Return only scenarios that are supported by what was actually observed.',
      '',
      '## Output',
      '- Submit the structured plan with planner_submit_plan.',
      '- Do not call planner_save_plan and do not write or modify any workspace file.',
      '- Present the plan and the evidence/limitations in your final response for human review.',
    ].join('\n'),
  },
  'playwright-test-generator.agent.md': {
    tools: [
      'browser_snapshot',
      'browser_wait_for',
      'browser_verify_element_visible',
      'browser_verify_list_visible',
      'browser_verify_text_visible',
      'browser_verify_value',
      'generator_setup_page',
      'generator_read_log',
    ],
    instructions: [
      'You are a read-only Playwright Test Generator for the FitControl agent lab.',
      '',
      '## Authorized scope',
      '- Work only from a human-approved plan for anonymous access and the public login page.',
      '- Begin with generator_setup_page, passing the approved plan and seed file "tests/seed.spec.ts".',
      '- Inspect only the page prepared by generator_setup_page; the generator has no navigation tool in this lab.',
      '- Use visibility/value verification tools only. Never click, type, submit, authenticate, upload files, or execute browser code.',
      '- Do not infer workflows or tests beyond the approved plan and observed page.',
      '',
      '## Test proposal',
      '- Preserve every approved assertion and explicitly identify requirements that cannot be exercised without interaction.',
      '- Do not duplicate the existing seed assertions without explaining the additional value.',
      '- Retrieve the observation log with generator_read_log before drafting source.',
      '- Draft one test at a time and include its proposed path under tests/generated/.',
      '- Return the complete proposed TypeScript test source in your response for human review.',
      '- Do not call generator_write_test and do not write, overwrite, or modify any workspace file.',
      '- Do not weaken assertions, skip tests, or add test suppression to make a proposal appear successful.',
      '',
      '## Output',
      '- Explain the mapping from each approved plan expectation to its assertion.',
      '- Mark assumptions, unverified behavior, and any plan items that cannot safely be generated.',
      '- A human must review and apply any proposed file change.',
    ].join('\n'),
  },
  'playwright-test-healer.agent.md': {
    tools: [],
    instructions: [
      'The Playwright Test Healer is intentionally disabled in this lab.',
      '',
      '- The official test_run and test_debug tools accept arbitrary test locations or IDs; they are not technically restricted to the seed test.',
      '- Prompt instructions alone are not a security boundary for preventing execution of an unreviewed or state-mutating test.',
      '- Do not attempt to run, debug, edit, or modify any test.',
      '- This agent remains unavailable until a separately reviewed MCP wrapper enforces an exact allowlist for tests/seed.spec.ts.',
      '- For now, report that diagnostic automation is deferred and request a human-controlled test run if evidence is needed.',
    ].join('\\n'),
  }
};

function fail(message) {
  console.error(message);
  process.exitCode = 1;
}

function frontMatterParts(source, file) {
  const match = source.match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/);
  if (!match)
    throw new Error('Frontmatter YAML inválido: ' + file);
  return { header: match[1].split('\n') };
}

function removeExistingToolsBlock(lines) {
  const result = [];
  let skipping = false;

  for (const line of lines) {
    if (/^tools:\s*$/.test(line)) {
      skipping = true;
      continue;
    }
    if (skipping) {
      if (/^\S/.test(line) || line.trim() === '') {
        skipping = false;
      } else {
        continue;
      }
    }
    if (line.trim() !== '')
      result.push(line);
  }
  return result;
}

function buildMcpBlock(toolNames) {
  return [
    'mcp-servers:',
    '  playwright-test:',
    '    type: stdio',
    '    command: node',
    '    args:',
    '      - ' + CLI,
    '      - run-test-mcp-server',
    '      - --config=' + CONFIG,
    ...(toolNames.length ? ['    tools:', ...toolNames.map(name => '      - ' + name)] : ['    tools: []']),
  ];
}

function parseTopLevelTools(header) {
  const start = header.findIndex(line => line.trim() === 'tools:' || line.trim() === 'tools: []');
  if (start < 0)
    throw new Error('Lista de ferramentas do agente ausente.');
  if (header[start].trim() === 'tools: []')
    return [];
  const result = [];
  for (let i = start + 1; i < header.length && /^  - /.test(header[i]); i++) {
    const match = header[i].match(/^  - "playwright-test\/([^"]+)"$/);
    if (!match)
      throw new Error('Entrada de ferramenta fora do formato esperado: ' + header[i]);
    result.push(match[1]);
  }
  return result;
}

function parseMcpTools(header) {
  const start = header.findIndex(line => line.trim() === 'mcp-servers:');
  const toolsIndex = header.findIndex((line, index) => index > start && (line.trim() === 'tools:' || line.trim() === 'tools: []'));
  if (start < 0 || toolsIndex < 0)
    throw new Error('Lista MCP de ferramentas ausente.');
  if (header[toolsIndex].trim() === 'tools: []')
    return [];
  const result = [];
  for (let i = toolsIndex + 1; i < header.length && /^      - /.test(header[i]); i++)
    result.push(header[i].trim().slice(2));
  return result;
}

function assertSameArray(actual, expected, label) {
  if (JSON.stringify(actual) !== JSON.stringify(expected))
    throw new Error(label + ' divergente. Esperado: ' + expected.join(', ') + '; recebido: ' + actual.join(', '));
}

function hardenAgent(file, definition) {
  const filePath = path.join(ROOT, '.github', 'agents', file);
  if (!fs.existsSync(filePath))
    throw new Error('Agente ausente após init-agents: ' + filePath);

  const source = fs.readFileSync(filePath, 'utf8');
  const { header } = frontMatterParts(source, file);
  if (!header.some(line => line.startsWith('name:')))
    throw new Error('Campo name ausente: ' + file);

  const mcpIndex = header.findIndex(line => line.trim() === 'mcp-servers:');
  if (mcpIndex < 0)
    throw new Error('Bloco mcp-servers ausente: ' + file);

  const baseHeader = removeExistingToolsBlock(header.slice(0, mcpIndex));
  const modelIndex = baseHeader.findIndex(line => line.startsWith('model:'));
  if (modelIndex < 0)
    throw new Error('Campo model ausente: ' + file);

  const scopedTools = definition.tools.length
    ? ['tools:', ...definition.tools.map(tool => '  - "playwright-test/' + tool + '"')]
    : ['tools: []'];
  baseHeader.splice(modelIndex, 0, ...scopedTools);

  const hardened = [
    '---',
    ...baseHeader,
    ...buildMcpBlock(definition.tools),
    '---',
    '',
    definition.instructions,
    '',
  ].join('\n');

  fs.writeFileSync(filePath, hardened);

  const generated = fs.readFileSync(filePath, 'utf8');
  const parsed = frontMatterParts(generated, file);
  assertSameArray(parseTopLevelTools(parsed.header), definition.tools, file + ' agent tools');
  assertSameArray(parseMcpTools(parsed.header), definition.tools, file + ' MCP tools');

  const forbidden = [
    'browser_navigate',
    'browser_click',
    'browser_type',
    'browser_file_upload',
    'browser_run_code_unsafe',
    'browser_evaluate',
    'generator_write_test',
    'planner_save_plan',
    'test_run',
    'test_debug',
  ];
  for (const tool of forbidden) {
    if (parseTopLevelTools(parsed.header).includes(tool) || parseMcpTools(parsed.header).includes(tool))
      throw new Error('Ferramenta proibida habilitada em ' + file + ': ' + tool);
  }

  if (generated.includes('tools:\n      - "*"'))
    throw new Error('Wildcard MCP permaneceu habilitado: ' + file);
  if (!generated.includes('command: node') || !generated.includes(CLI) || !generated.includes(CONFIG))
    throw new Error('Comando MCP não aponta para a instalação/configuração isoladas: ' + file);

  return generated;
}

try {
  for (const [file, definition] of Object.entries(agents)) {
    hardenAgent(file, definition);
    console.log('Agente verificado: ' + file + ' (' + definition.tools.length + ' ferramentas allowlisted)');
  }

  const mcpPath = path.join(ROOT, '.vscode', 'mcp.json');
  if (!fs.existsSync(mcpPath))
    throw new Error('.vscode/mcp.json não foi gerado pelo inicializador.');

  const mcp = JSON.parse(fs.readFileSync(mcpPath, 'utf8'));
  const server = mcp.servers?.[MCP_SERVER];
  if (!server)
    throw new Error('Servidor Playwright não encontrado em .vscode/mcp.json.');

  server.command = 'node';
  server.args = [CLI, 'run-test-mcp-server', '--config=' + CONFIG];
  fs.writeFileSync(mcpPath, JSON.stringify(mcp, null, 2) + String.fromCharCode(10));

  const verified = JSON.parse(fs.readFileSync(mcpPath, 'utf8'));
  if (verified.servers[MCP_SERVER].command !== 'node' ||
      verified.servers[MCP_SERVER].args[1] !== 'run-test-mcp-server' ||
      verified.servers[MCP_SERVER].args[2] !== '--config=' + CONFIG)
    throw new Error('Configuração MCP local inválida.');

  if (!fs.existsSync(path.join(ROOT, 'tests', 'agent-lab', 'package-lock.json')))
    throw new Error('package-lock.json do laboratório não foi encontrado.');

  console.log('Configuração MCP local e lockfile validados.');
} catch (error) {
  fail(error instanceof Error ? error.stack ?? error.message : String(error));
}
