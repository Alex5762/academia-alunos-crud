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
npm install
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

Use VS Code 1.105 ou superior para a experiência agentic. Depois de executar `npm install` no laboratório, volte à raiz do repositório e execute o CLI local da dependência isolada:

```bash
node tests/agent-lab/node_modules/@playwright/test/cli.js init-agents --loop=vscode --config=tests/agent-lab/playwright.config.ts
```

O comando gera as definições VS Code em `.github/chatmodes/` e adiciona a configuração do servidor em `.vscode/mcp.json`. Ele também cria `specs/README.md` quando a pasta `specs/` ainda não existe. Revise todos esses arquivos antes de versioná-los.

Como o pacote está instalado dentro de `tests/agent-lab`, a configuração padrão gerada para o MCP (`npx playwright run-test-mcp-server`) não deve ser mantida sem adaptação: ela poderia não localizar a dependência local quando iniciada a partir da raiz. Ajuste **somente** a entrada `playwright-test` em `.vscode/mcp.json` para usar o CLI do laboratório:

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

Preserve as demais entradas existentes no arquivo. O diretório `.vscode/` é ignorado pelo Git; a configuração MCP é local ao VS Code/Codespace. Recarregue a janela ou reinicie o servidor MCP após a alteração.

## Critérios para avançar

1. O seed test passa em Chromium, sem depender de dados de negócio.
2. O Planner gera um plano fiel ao escopo realmente explorado.
3. O Generator cria um teste executável, revisado manualmente.
4. O Healer é avaliado somente diante de uma falha controlada em laboratório. Não aceitar `skip` ou alteração de asserção como correção sem verificar o comportamento funcional.
5. Nenhum arquivo de produção ou o script E2E existente é alterado pelo agente sem revisão explícita.
6. Antes de integrar testes adicionais ao CI, gerar e revisar um lockfile, documentar a forma de instalação e avaliar o custo de execução.

A próxima expansão deverá usar uma conta de teste e um banco descartável provisionados de forma controlada. Só depois comparamos estabilidade, cobertura e custo operacional com o runner atual.

## Referências oficiais

- [Playwright Test Agents](https://playwright.dev/docs/test-agents)
- [Playwright Test CLI](https://playwright.dev/docs/test-cli)
- [Playwright Test for VS Code](https://playwright.dev/docs/getting-started-vscode)
