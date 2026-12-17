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
      'browser_navigate',
      'browser_snapshot',
      'browser_console_messages',
      'browser_network_requests',
      'browser_take_screenshot',
      'planner_setup_page',
      'planner_save_plan',
    ],
    policy: [
      '## FitControl lab scope and safety — overrides generic exploration above',
      '- Explore only anonymous access and the public login screen for this first session.',
      '- Use navigation and read-only inspection only. Do not click, type, submit forms, upload files, execute browser code, or authenticate.',
      '- Do not attempt account discovery or inspect hidden application state.',
      '- Do not create, edit, delete, activate, cancel, or otherwise mutate application data.',
      '- Save the first plan to specs/agent-lab/anonymous-access.md.',
      '- Do not infer authenticated workflows from the login screen; list them as out of scope.',
      '- If a required observation would need an unavailable interaction tool, record it as not tested instead of attempting a workaround.',
    ],
  },
  'playwright-test-generator.agent.md': {
    tools: [
      'browser_navigate',
      'browser_snapshot',
      'browser_wait_for',
      'browser_verify_element_visible',
      'browser_verify_list_visible',
      'browser_verify_text_visible',
      'browser_verify_value',
      'generator_setup_page',
      'generator_read_log',
      'generator_write_test',
    ],
    policy: [
      '## FitControl lab constraints — overrides generic generation steps above',
      '- Generate tests only for the anonymous/public login scope described in the approved plan.',
      '- Use only the approved plan content supplied to you; do not infer additional scenarios.',
      '- Write new specifications only under tests/agent-lab/tests/generated/.',
      '- Never overwrite seed.spec.ts, another generated test, the Playwright configuration, package manifests, lockfiles, workflow files, application code, migrations, or database fixtures.',
      '- Use read-only navigation and verification only. Do not click, type, submit forms, upload files, authenticate, or perform actions that mutate application state.',
      '- Preserve every approved assertion; do not silently weaken expected behavior or remove coverage.',
      '- If the approved plan requires an interaction, mark it out of scope for this read-only lab and stop rather than attempting it.',
    ],
  },
  'playwright-test-healer.agent.md': {
    tools: [
      'browser_console_messages',
      'browser_network_requests',
      'browser_snapshot',
      'test_debug',
      'test_list',
      'test_run',
    ],
    policy: [
      '## FitControl lab safeguards — override generic remediation suggestions above',
      '- This agent is diagnostic and read-only in the FitControl lab. Do not edit or write files.',
      '- Never use test.fixme(), test.skip(), test.describe.skip(), quarantine, or any other mechanism to hide a failing test.',
      '- Never delete, disable, weaken, remove, or rewrite an assertion merely to make the test pass.',
      '- Never edit application code, authentication logic, database code, migrations, fixtures, workflow files, environment configuration, test files, package manifests, or lockfiles.',
      '- Use test_run and test_debug only for tests under tests/agent-lab/tests/ and only against the configured disposable environment.',
      '- If a failure reveals an application defect, environment defect, missing prerequisite, data mutation, or uncertain root cause, stop and report evidence.',
      '- Provide a proposed test-only correction in the report, but leave all changes for a separately reviewed human action.',
      '- A diagnosis is not a fix; report whether the existing test passes without modifying it.',
    ],
  },
};

function fail(message) {
  console.error(message);
  process.exitCode = 1;
}

function frontMatterParts(source, file) {
  const match = source.match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/);
  if (!match)
    throw new Error('Frontmatter YAML inválido: ' + file);
  return { header: match[1].split('\n'), body: match[2].trimEnd() };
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
  const lines = [
    'mcp-servers:',
    '  playwright-test:',
    '    type: stdio',
    '    command: node',
    '    args:',
    '      - ' + CLI,
    '      - run-test-mcp-server',
    '      - --config=' + CONFIG,
    '    tools:',
    ...toolNames.map(name => '      - ' + name),
  ];
  return lines;
}

function hardenAgent(file, definition) {
  const filePath = path.join(ROOT, '.github', 'agents', file);
  if (!fs.existsSync(filePath))
    throw new Error('Agente ausente após init-agents: ' + filePath);

  const source = fs.readFileSync(filePath, 'utf8');
  const { header, body } = frontMatterParts(source, file);
  if (!header.some(line => line.startsWith('name:')))
    throw new Error('Campo name ausente: ' + file);

  const mcpIndex = header.findIndex(line => line.trim() === 'mcp-servers:');
  if (mcpIndex < 0)
    throw new Error('Bloco mcp-servers ausente: ' + file);

  const baseHeader = removeExistingToolsBlock(header.slice(0, mcpIndex));
  const modelIndex = baseHeader.findIndex(line => line.startsWith('model:'));
  if (modelIndex < 0)
    throw new Error('Campo model ausente: ' + file);

  const scopedTools = [
    'tools:',
    ...definition.tools.map(tool => '  - "playwright-test/' + tool + '"'),
  ];
  baseHeader.splice(modelIndex, 0, ...scopedTools);

  const mcpBlock = buildMcpBlock(definition.tools);
  const policy = definition.policy.join('\n');
  const hardened = [
    '---',
    ...baseHeader,
    ...mcpBlock,
    '---',
    body,
    '',
    policy,
    '',
  ].join('\n');

  if (hardened.includes('browser_run_code_unsafe') || hardened.includes('browser_file_upload') || hardened.includes('tools:\n      - "*"'))
    throw new Error('Ferramenta ampla permaneceu habilitada: ' + file);

  fs.writeFileSync(filePath, hardened);
  return hardened;
}

try {
  for (const [file, definition] of Object.entries(agents)) {
    const source = hardenAgent(file, definition);
    for (const tool of definition.tools) {
      if (!source.includes('"playwright-test/' + tool + '"'))
        throw new Error('Permissão ausente no cabeçalho: ' + file + ' / ' + tool);
    }
    console.log('Permissões mínimas aplicadas: ' + file + ' (' + definition.tools.length + ' ferramentas)');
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
      verified.servers[MCP_SERVER].args[1] !== 'run-test-mcp-server')
    throw new Error('Configuração MCP local inválida.');

  if (!fs.existsSync(path.join(ROOT, 'tests', 'agent-lab', 'package-lock.json')))
    throw new Error('package-lock.json do laboratório não foi gerado.');

  console.log('Configuração MCP e lockfile validados.');
} catch (error) {
  fail(error instanceof Error ? error.stack ?? error.message : String(error));
}
