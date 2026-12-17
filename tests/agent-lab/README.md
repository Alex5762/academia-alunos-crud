# Laboratório Playwright Test Agents — FitControl

## Objetivo e limites

Este laboratório avalia o runner `@playwright/test` e os agentes Planner, Generator e Healer sem substituir nem alterar o teste E2E atual (`tests/e2e-fitcontrol.mjs`).

- Dependência isolada em `tests/agent-lab/package.json`.
- Playwright Test fixado em `1.65.2`, a mesma versão do pacote usada pelo E2E atual. A primeira comparação concentra-se no runner, não numa atualização de versão.
- Primeiro escopo: Chromium e acesso anônimo à rota protegida.
- Nenhum cadastro, login, alteração de estado ou gravação de dados é feito pelo teste inicial.
- Nenhum workflow principal é alterado nesta fase.

## Pré-requisitos

- Node.js 24 e npm.
- PHP CLI com PDO MySQL habilitado.
- Um banco **descartável** existente e acessível pela aplicação.
- Aplicação FitControl servida localmente, por padrão em `http://127.0.0.1:8080`.

A rota `index.php` carrega `conexao.php` antes de redirecionar o visitante anônimo. Portanto, o teste precisa de uma conexão PDO válida com um banco existente, embora esse cenário não precise de tabelas, migrations ou usuários: sem uma sessão autenticada, a verificação de autenticação redireciona antes de consultar os dados do usuário.

**Nunca aponte o laboratório para banco de produção.**

A conexão pode ser configurada pelo arquivo local ignorado pelo Git (`config/database.local.php`, com `APP_ENV` ausente ou `local`) ou pelas variáveis `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD`. Consulte `conexao.php` antes de iniciar o servidor.

## Instalação e execução

A partir da raiz do repositório:

```bash
cd tests/agent-lab
npm ci
npx playwright install chromium
npm test
```

O teste usa `BASE_URL`; quando a aplicação estiver em outro endereço, defina a variável antes de executar.

Linux / Codespaces:

```bash
BASE_URL=http://127.0.0.1:8080 npm test
```

PowerShell:

```powershell
$env:BASE_URL = "http://127.0.0.1:8080"
npm test
```

Com o banco descartável e a conexão configurados no mesmo ambiente, inicie o servidor PHP na raiz do repositório:

```bash
php -S 127.0.0.1:8080 -t .
```

O servidor precisa receber as variáveis de ambiente de conexão apropriadas. Não coloque senhas em arquivos versionados, argumentos persistentes ou logs.

## Inicializar os agentes no VS Code

Use VS Code 1.105 ou superior para a experiência agentic. Depois de executar `npm install` no laboratório, volte à raiz do repositório e execute:

```bash
node tests/agent-lab/node_modules/@playwright/test/cli.js init-agents --loop=vscode --config=tests/agent-lab/playwright.config.ts
```

Na versão 1.65.2, `--loop=vscode` gera agentes no formato atual do GitHub Copilot em `.github/agents/` e configura o servidor MCP em `.vscode/mcp.json`. O inicializador também pode criar `.github/workflows/copilot-setup-steps.yml` para o ambiente do coding agent. **Revise esse workflow gerado antes de mantê-lo ou publicá-lo**; ele não faz parte dos workflows de teste do FitControl e não deve ser integrado automaticamente.

A opção `--loop=vscode-legacy` gera chatmodes antigos em `.github/chatmodes/`; não é a opção recomendada para o fluxo atual.

O comando recebe `--config` para localizar o projeto de seed. A configuração de testes permanece em `tests/agent-lab/playwright.config.ts`; não mova nem substitua a configuração do E2E existente.

### Ajustar o servidor MCP para a dependência isolada

O inicializador cria a entrada `playwright-test` em `.vscode/mcp.json` usando `npx playwright run-test-mcp-server`. Como a dependência está instalada dentro de `tests/agent-lab`, ajuste **somente** essa entrada para apontar ao CLI local e à configuração isolada:

```json
{
  "type": "stdio",
  "command": "node",
  "args": [
    "tests/agent-lab/node_modules/@playwright/test/cli.js",
    "run-test-mcp-server",
    "--config=tests/agent-lab/playwright.config.ts"
  ]
}
```

Preserve as demais entradas existentes no arquivo. O diretório `.vscode/` é ignorado pelo Git; essa configuração MCP é local ao VS Code/Codespace. Recarregue a janela ou reinicie o servidor MCP após a alteração.

## Hardening das definições geradas

O workflow de laboratório gera os agentes em um ambiente descartável e aplica `tests/agent-lab/scripts/harden-agents.mjs` antes de publicar o artefato. O script substitui as permissões amplas do template oficial por allowlists individuais no frontmatter do Copilot e na configuração MCP de cada agente.

Em seguida, `tests/agent-lab/scripts/validate-agent-tool-contract.mjs` compara essas allowlists com o registro real de ferramentas MCP da versão instalada do Playwright. A validação falha se encontrar ferramenta inexistente, divergência entre as duas listas, ferramenta explicitamente proibida ou Healer com permissões.

Permissões atuais do laboratório:

- **Planner:** snapshot, mensagens de console, preparação da página-semente e submissão estruturada do plano. Não navega, não interage e não grava arquivos.
- **Generator:** snapshot, espera e verificações de visibilidade/valor, preparação da página-semente e leitura do log. Não navega, não interage e não grava testes; deve apenas propor código para revisão humana.
- **Healer:** desabilitado (`tools: []`). As ferramentas oficiais `test_run` e `test_debug` aceitam caminhos/IDs arbitrários, portanto instruções no prompt não são uma barreira técnica suficiente para limitar sua execução ao seed. Só reavaliar após criar um wrapper MCP com allowlist de caminho aplicada no servidor.

Para reproduzir a geração e o hardening localmente, execute o inicializador e depois os scripts na ordem:

```bash
node tests/agent-lab/node_modules/@playwright/test/cli.js init-agents --loop=vscode --config=tests/agent-lab/playwright.config.ts
node tests/agent-lab/scripts/harden-agents.mjs
node tests/agent-lab/scripts/validate-agent-tool-contract.mjs
```

O workflow mantém as definições geradas como artefato de CI, não como arquivos versionados automaticamente. Revise o conteúdo do artefato antes de qualquer uso interativo. O MCP ainda precisa ser conectado manualmente no VS Code/Copilot; o CI não comprova uma sessão real de agente.

## Critérios para avançar

1. O seed test passa em Chromium, sem depender de dados de negócio.
2. O contrato das ferramentas dos agentes corresponde ao registro real do Playwright 1.65.2.
3. O Planner é exercitado em sessão interativa isolada e produz um plano fiel às observações reais, sem interações ou gravações.
4. O Generator é exercitado somente com plano aprovado e deve propor código sem gravar arquivos.
5. O Healer permanece desabilitado até existir um wrapper que imponha a allowlist do seed no servidor, não apenas no prompt.
6. Nenhum arquivo de produção ou o script E2E existente é alterado sem revisão explícita.
7. Qualquer workflow de setup criado pelo inicializador deve ser revisado separadamente e não será integrado por padrão.

A próxima expansão deverá usar uma conta de teste e um banco descartável provisionados de forma controlada. Só depois comparamos estabilidade, cobertura e custo operacional com o runner atual.

## Referências oficiais

- [Playwright Test Agents](https://playwright.dev/docs/test-agents)
- [Playwright Test CLI](https://playwright.dev/docs/test-cli)
- [Playwright Test for VS Code](https://playwright.dev/docs/getting-started-vscode)
- [Código do inicializador na versão 1.65.2](https://github.com/microsoft/playwright/blob/v1.65.2/packages/playwright/src/agents/generateAgents.ts)
