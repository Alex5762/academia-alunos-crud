#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const ROOT = process.cwd();
const require = createRequire(import.meta.url);

function assert(condition, message) {
  if (!condition)
    throw new Error(message);
}

function readFrontmatter(file) {
  const source = fs.readFileSync(file, 'utf8');
  const match = source.match(/^---\r?\n([\s\S]*?)\r?\n---\r?\n/);
  assert(match, 'Frontmatter ausente ou inválido: ' + file);
  return match[1].split(/\r?\n/);
}

function readAgentTools(lines) {
  const start = lines.findIndex(line => line === 'tools:' || line === 'tools: []');
  assert(start >= 0, 'Lista de ferramentas ausente no agente.');
  if (lines[start] === 'tools: []')
    return [];
  const result = [];
  for (let i = start + 1; i < lines.length && /^  - /.test(lines[i]); i++) {
    const match = lines[i].match(/^  - "playwright-test\/([^"]+)"$/);
    assert(match, 'Ferramenta de agente fora do formato esperado: ' + lines[i]);
    result.push(match[1]);
  }
  return result;
}

function readMcpTools(lines) {
  const mcp = lines.findIndex(line => line === 'mcp-servers:');
  const start = lines.findIndex((line, index) => index > mcp && (line === '    tools:' || line === '    tools: []'));
  assert(mcp >= 0 && start >= 0, 'Lista MCP de ferramentas ausente.');
  if (lines[start] === '    tools: []')
    return [];
  const result = [];
  for (let i = start + 1; i < lines.length && /^      - /.test(lines[i]); i++)
    result.push(lines[i].trim().slice(2));
  return result;
}

function sameArray(actual, expected, message) {
  assert(JSON.stringify(actual) === JSON.stringify(expected), message +
    '\nEsperado: ' + expected.join(', ') + '\nObtido: ' + actual.join(', '));
}

try {
  const playwrightPackage = require.resolve('playwright/package.json');
  const playwrightRoot = path.dirname(playwrightPackage);
  const backendPath = path.join(playwrightRoot, 'lib', 'mcp', 'test', 'testBackend.js');
  assert(fs.existsSync(backendPath), 'Módulo interno de ferramentas do Playwright não encontrado: ' + backendPath);

  const { testServerBackendTools } = require(backendPath);
  assert(Array.isArray(testServerBackendTools), 'Registro de ferramentas MCP do Playwright não exportado.');

  const available = new Set(testServerBackendTools.map(tool => tool.schema.name));
  assert(available.size > 0, 'O Playwright não registrou ferramentas MCP.');

  const agents = [
    'playwright-test-planner.agent.md',
    'playwright-test-generator.agent.md',
    'playwright-test-healer.agent.md',
  ];
  const forbidden = new Set([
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
  ]);

  for (const name of agents) {
    const file = path.join(ROOT, '.github', 'agents', name);
    const lines = readFrontmatter(file);
    const agentTools = readAgentTools(lines);
    const mcpTools = readMcpTools(lines);

    sameArray(mcpTools, agentTools, name + ': allowlist do cabeçalho e MCP divergentes.');

    for (const tool of agentTools) {
      assert(available.has(tool), name + ': ferramenta não existe em Playwright 1.65.2: ' + tool);
      assert(!forbidden.has(tool), name + ': ferramenta proibida habilitada: ' + tool);
    }

    if (name === 'playwright-test-healer.agent.md')
      assert(agentTools.length === 0, 'Healer deveria permanecer desabilitado neste laboratório.');

    console.log(name + ': ' + agentTools.length + ' ferramentas válidas; allowlists alinhadas.');
  }

  assert(available.has('planner_setup_page') && available.has('planner_submit_plan'),
    'Ferramentas necessárias do Planner ausentes no Playwright.');
  assert(available.has('generator_setup_page') && available.has('generator_read_log'),
    'Ferramentas necessárias do Generator ausentes no Playwright.');

  console.log('Contrato MCP validado contra o registro real do Playwright ' +
    require(path.join(playwrightRoot, 'package.json')).version + '.');
  console.log('Ferramentas registradas no servidor: ' + available.size + '.');
} catch (error) {
  console.error(error instanceof Error ? error.stack ?? error.message : String(error));
  process.exitCode = 1;
}
