# Guia operacional de ferramentas de QA — FitControl

**Atualizado em:** 15/12/2026  
**Escopo:** ferramentas gratuitas/open source, uso local no VS Code e automação no GitHub Actions.  
**Status:** guia de adoção gradual; nem todas as ferramentas abaixo já estão instaladas no projeto.

## 1. Objetivo

Este documento explica quais ferramentas vamos usar no FitControl, o que cada uma valida, os pré-requisitos, como executar localmente e onde faz sentido integrá-las ao GitHub Actions.

A regra é não instalar ferramentas por instalar. Cada ferramenta deve cobrir um risco real e produzir evidências que possamos revisar.

**Regra de segurança:** testes de banco, carga e segurança devem usar ambiente isolado, dados fictícios e banco descartável. Nunca executar testes destrutivos ou scans ativos contra o banco pessoal ou produção.

## 2. Estado atual do repositório

Na branch \`main\` consultada para esta documentação:

| Área | Estado observado |
|---|---|
| GitHub Actions | Já executa Foundation, testes PHP/shell, integrações HTTP, MySQL 8.0 e MariaDB 10.11. |
| Playwright | Já existe um fluxo E2E próprio em \`tests/e2e-fitcontrol.mjs\`, executado em Chromium, Firefox e WebKit. |
| Playwright Test Runner | Ainda não foi confirmado. O fluxo atual importa a biblioteca \`playwright\` diretamente e roda com \`node\`, não com \`npx playwright test\`. |
| Dependências Node | O workflow instala Playwright 1.65.2 durante a execução; não há \`package.json\`/lockfile na raiz. |
| PHPUnit / PHPStan | Ainda não estão configurados como dependências do projeto. |
| Composer Audit | Ainda não está configurado; não há \`composer.json\`/ \`composer.lock\` na raiz. |
| axe-core | Ainda não está integrado aos testes de navegador. |
| Trivy / OWASP ZAP / k6 | Não fazem parte dos workflows atuais consultados. |

Workflows existentes:

- \`.github/workflows/ci.yml\`: validação de fundação, sintaxe e banco.
- \`.github/workflows/playwright-e2e.yml\`: E2E em Chromium, Firefox e WebKit.
- \`.github/workflows/release-validation.yml\`: encadeia Foundation e Playwright e publica o resumo.

**Importante:** a documentação não afirma que as ferramentas planejadas já estão instaladas ou aprovadas. A adoção será feita em mudanças isoladas, preservando os checks existentes.

## 3. Matriz de ferramentas

| Ferramenta | Finalidade | Uso local / VS Code | GitHub Actions | Decisão |
|---|---|---|---|---|
| GitHub Actions | Orquestrar verificações | Aba Actions e terminal do VS Code | Sim; já usado | Manter |
| Playwright | E2E e compatibilidade de navegadores | CLI e extensão oficial do VS Code | Sim; já usado | Manter e evoluir |
| Playwright Test Agents | Planejar, gerar e auxiliar a manutenção de testes | Codex ou agente do VS Code | Os testes gerados rodam no CI; os agentes não precisam rodar em cada PR | Laboratório separado |
| PHPUnit 11.5 | Testes unitários e de integração PHP | CLI no terminal integrado | Sim | Adotar após decidir gestão de dependências |
| PHPStan | Análise estática de PHP | CLI no terminal integrado | Sim | Adotar gradualmente |
| Composer Audit | Vulnerabilidades e políticas de dependências PHP | \`composer audit\` | Sim | Adotar quando houver Composer |
| Trivy | Vulnerabilidades, segredos e configurações | CLI; extensão oficial opcional | Sim, via Action ou CLI | Adotar primeiro em modo informativo |
| axe-core | Verificações automatizadas de acessibilidade | Integrado ao Playwright | Sim, dentro da suíte de navegador | Adotar com a integração Playwright |
| OWASP ZAP Baseline | Análise dinâmica passiva da aplicação web | Desktop ou Docker | Sim; manual/agendado no início | Complementar |
| k6 | Testes de carga e desempenho | CLI ou Docker | Sim; manual/agendado no início | Opcional, após definir metas |

## 4. Pré-requisitos gerais

Para trabalhar localmente no FitControl:

- **PHP CLI 8.2 ou compatível**, com \`pdo_mysql\`. PHPUnit 11 requer PHP 8.2 e extensões \`ctype\`, \`dom\`, \`filter\`, \`json\`, \`libxml\`, \`mbstring\`, \`tokenizer\` e \`xmlwriter\`. A extensão \`phar\` é necessária se for usada a distribuição PHAR.
- **Node.js 24**, para manter alinhamento com o workflow E2E atual. A extensão Playwright do VS Code também requer Node.js.
- **Git** e o repositório clonado.
- **Banco descartável MySQL/MariaDB** quando o teste exigir persistência.
- **Composer**, somente quando decidirmos introduzir \`composer.json\` e \`composer.lock\` para dependências PHP de desenvolvimento.
- **Docker**, para executar ZAP em container local. Se Docker/socket não estiver disponível dentro do Codespace, usar a execução no GitHub Actions ou a aplicação desktop do ZAP; não instalar Docker-in-Docker só para isso.

As ferramentas listadas não exigem, por si só, conta paga nem chave de API. A exceção prática é o uso dos Playwright Test Agents com um agente de IA: o Playwright fornece as definições dos agentes, mas o uso do modelo/agente escolhido depende do acesso e dos limites do respectivo serviço.

## 5. Playwright e Playwright Test Agents

### Para que serve

Playwright automatiza navegadores. No FitControl, já é usado para validar fluxos reais de login, cadastro, edição, filtros, inativação/reativação e navegação nos três engines.

Os Test Agents são auxiliares para acelerar a criação/manutenção dos testes:

- **Planner:** explora a aplicação e produz um plano Markdown de cenários.
- **Generator:** converte o plano em arquivos de teste Playwright.
- **Healer:** reproduz uma falha e sugere ajustes; pode inclusive marcar um teste como ignorado se entender que a funcionalidade está quebrada.

A saída do Healer precisa de revisão humana. Um teste ignorado ou alterado não prova que o defeito funcional foi corrigido.

### O que já temos no FitControl

O workflow \`playwright-e2e.yml\` instala Playwright 1.65.2, Node 24 e os navegadores Chromium, Firefox e WebKit. Em seguida executa:

\`\`\`bash
node tests/e2e-fitcontrol.mjs
\`\`\`

O teste atual usa a API de baixo nível do pacote \`playwright\`. Ele **não é ainda** uma suíte configurada com o runner \`@playwright/test\`.

### Executar o fluxo atual localmente

Com a aplicação iniciada em ambiente local e banco descartável preparado:

\`\`\`bash
npm install --ignore-scripts --no-save --no-package-lock playwright@1.65.2
npx playwright install chromium firefox webkit
BASE_URL=http://127.0.0.1:8080 node tests/e2e-fitcontrol.mjs
\`\`\`

No PowerShell:

\`\`\`powershell
$env:BASE_URL = "http://127.0.0.1:8080"
node tests/e2e-fitcontrol.mjs
\`\`\`

O segredo de teste/provisionamento deve ser fornecido apenas pelo ambiente isolado e pelas variáveis esperadas pelo script. Não incluir senhas em arquivos versionados, argumentos persistentes ou logs.

### Extensão do VS Code

Instalar **Playwright Test for VS Code**, da Microsoft:

- Marketplace: https://marketplace.visualstudio.com/items?itemName=ms-playwright.playwright
- ID: \`ms-playwright.playwright\`
- Recursos: explorar testes, executar, depurar e visualizar resultados no editor.

A extensão é mais útil quando o projeto usa o runner \`@playwright/test\`. O script atual \`tests/e2e-fitcontrol.mjs\` é executado diretamente com Node e pode não aparecer no Test Explorer como um teste Playwright Test.

### Habilitar Test Agents

Fazer isso em branch de laboratório, depois de decidir a migração gradual para \`@playwright/test\` e adicionar uma configuração persistente do Playwright. A documentação oficial apresenta:

\`\`\`bash
npx playwright init-agents --loop=codex
\`\`\`

Ou, para integração com o fluxo de agente do VS Code:

\`\`\`bash
npx playwright init-agents --loop=vscode
\`\`\`

O comando gera definições e convenções dos agentes no repositório. A documentação do Playwright indica VS Code 1.105 ou superior para a experiência agentic no VS Code. Regenerar as definições quando a versão do Playwright for atualizada.

**Não substituir o teste E2E atual automaticamente.** Primeiro executar o laboratório em paralelo, comparar cobertura e estabilidade e só então decidir se vale migrar o runner.

Referências:

- https://playwright.dev/docs/intro
- https://playwright.dev/docs/test-agents
- https://playwright.dev/docs/getting-started-vscode

## 6. PHPUnit 11.5

### Para que serve

Testa funções, classes e regras de negócio PHP diretamente, sem precisar abrir navegador. No FitControl, os primeiros candidatos são regras de senha, autorização, cálculo financeiro, matrícula, pagamentos e serviços de domínio.

### Compatibilidade

O projeto usa PHP 8.2. PHPUnit 11 requer PHP 8.2; PHPUnit 12 requer PHP 8.3, portanto a linha 11.5 é a escolha compatível com o runtime atual.

### Instalação recomendada, se adotarmos Composer

O repositório ainda não possui \`composer.json\` e \`composer.lock\` na raiz. A instalação abaixo cria esses arquivos e adiciona uma dependência de desenvolvimento; por isso, deve ser feita em branch própria e revisada:

\`\`\`bash
composer require --dev 'phpunit/phpunit:^11.5'
\`\`\`

Executar:

\`\`\`bash
vendor/bin/phpunit
\`\`\`

Alternativamente, PHPUnit pode ser mantido como PHAR versionado em \`tools/\`; nesse caso, fixar uma versão específica e verificar o SHA-256 publicado pelo projeto antes de usar. Não instalar PHPUnit globalmente nem expor \`vendor/\` ou \`tools/\` no webroot.

### VS Code e CI

Não é necessária extensão para executar PHPUnit. Usar o terminal integrado do VS Code. Uma extensão de Test Explorer é opcional e só deve ser escolhida depois de confirmar compatibilidade com a versão/configuração do PHPUnit.

No GitHub Actions, instalar PHP 8.2, instalar as dependências de desenvolvimento e executar \`vendor/bin/phpunit\`. O job deve usar o mesmo lockfile do ambiente local.

Referência: https://docs.phpunit.de/en/11.5/installation.html

## 7. PHPStan

### Para que serve

Analisa o código PHP sem executar a aplicação. Pode apontar tipos incompatíveis, argumentos incorretos, retornos inconsistentes e acessos a símbolos/propriedades inexistentes.

### Instalação

A forma recomendada é como dependência de desenvolvimento do Composer:

\`\`\`bash
composer require --dev phpstan/phpstan
\`\`\`

Primeira análise exploratória:

\`\`\`bash
vendor/bin/phpstan analyse --level=0 .
\`\`\`

Depois, criar um \`phpstan.neon\` com os caminhos reais do projeto, excluir diretórios gerados como \`vendor/\` e definir o nível adotado. Começar com uma linha de base realista e aumentar o rigor gradualmente; não bloquear a PR com centenas de apontamentos legados sem triagem.

Gerar uma baseline, quando necessário:

\`\`\`bash
vendor/bin/phpstan analyse --generate-baseline
\`\`\`

### VS Code e CI

Não é necessária uma extensão para executar PHPStan. Executar no terminal integrado; o VS Code pode mostrar os resultados do comando/diagnósticos, mas o resultado autoritativo deve ser o CLI no CI.

No GitHub Actions, usar a versão travada pelo \`composer.lock\` e executar o mesmo comando usado localmente.

Referência: https://phpstan.org/user-guide/getting-started

## 8. Composer Audit

### Para que serve

É um comando do próprio Composer, não um produto separado. Verifica dependências contra avisos de segurança e políticas de dependências, incluindo pacotes abandonados ou sinalizados.

### Pré-requisito no FitControl

Ainda não há \`composer.json\` nem \`composer.lock\` na raiz. O comando só terá cobertura útil depois que o projeto passar a manter suas dependências PHP com Composer e versionar o lockfile.

Com o lockfile presente:

\`\`\`bash
composer validate
composer audit --locked
\`\`\`

O comando deve rodar localmente e no CI. Um resultado sem alertas significa que não foram encontrados avisos nas fontes consultadas naquele momento; não garante ausência de vulnerabilidades desconhecidas.

### VS Code e CI

Não precisa de extensão do VS Code. Usar o terminal integrado. No GitHub Actions, instalar a versão de Composer escolhida, instalar dependências quando necessário e executar \`composer audit --locked\`.

Referência: https://getcomposer.org/doc/03-cli.md#audit

## 9. Trivy

### Para que serve

Scanner de segurança para filesystem/repositório e imagens de container. Pode procurar vulnerabilidades em dependências reconhecidas, configurações incorretas e segredos expostos.

### Instalação local

Instalar o binário Trivy para o sistema operacional ou usar a extensão oficial do VS Code, que também requer o binário do Trivy.

- Guia oficial: https://trivy.dev/latest/getting-started/
- Extensão VS Code: https://github.com/aquasecurity/trivy-vscode-extension

Comando inicial, em modo de relatório:

\`\`\`bash
trivy fs --scanners vuln,misconfig,secret .
\`\`\`

Para imagem Docker, quando existir uma imagem construída:

\`\`\`bash
trivy image nome-da-imagem:tag
\`\`\`

O scan de dependências depende de arquivos de manifesto/lock suportados. Como a raiz do FitControl ainda não mantém Composer ou npm lockfile, a cobertura de vulnerabilidades de bibliotecas será limitada até adotarmos esses manifestos. O scan de segredos e configurações continua útil.

### GitHub Actions

Pode ser executado pelo CLI instalado no runner ou pela Action oficial:

- https://github.com/aquasecurity/trivy-action

Adicionar em job separado, com versão revisada e Action fixada por SHA completo, seguindo a política do repositório. Começar publicando relatórios e triando os resultados; só definir falha bloqueante depois de revisar falsos positivos, severidade e política de exceções.

### VS Code

A extensão oficial é opcional. Ela auxilia a visualizar achados no editor, mas a execução CLI/CI continua sendo a fonte reproduzível.

## 10. axe-core com Playwright

### Para que serve

Faz verificações automatizadas de acessibilidade, como nomes acessíveis, uso de atributos ARIA, estrutura e alguns problemas de contraste. Não substitui avaliação manual com teclado, leitor de tela e revisão visual.

### Instalação

Após criarmos o manifesto Node e padronizarmos a suíte Playwright, adicionar:

\`\`\`bash
npm install --save-dev @axe-core/playwright
\`\`\`

Exemplo para uma suíte baseada em \`@playwright/test\`:

\`\`\`javascript
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

test("página não apresenta violações automatizadas", async ({ page }) => {
  await page.goto(process.env.BASE_URL ?? "http://127.0.0.1:8080");

  const results = await new AxeBuilder({ page }).analyze();

  expect(results.violations).toEqual([]);
});
\`\`\`

O exemplo é um ponto de partida; será necessário escolher as páginas, estados autenticados e componentes que representam os fluxos críticos.

### VS Code e CI

Não precisa de extensão específica. Os testes podem ser escritos/editados no VS Code e executados junto com o Playwright no GitHub Actions. O job precisa iniciar a aplicação e preparar dados fictícios antes de analisar as páginas.

Referência: https://github.com/dequelabs/axe-core-npm/tree/develop/packages/playwright

## 11. OWASP ZAP Baseline

### Para que serve

Analisa a aplicação web em execução. O Baseline Scan faz spider e análise passiva; não executa ataques ativos. É adequado para primeira automação em CI, desde que o alvo seja um ambiente controlado.

### Uso local

Opção 1: instalar o ZAP Desktop e configurar o endereço da aplicação de teste.

Opção 2: usar Docker em Linux, com a aplicação local já iniciada e acessível:

\`\`\`bash
docker run --rm -t \\
  -v "$PWD:/zap/wrk/:rw" \\
  --network host \\
  ghcr.io/zaproxy/zaproxy:stable \\
  zap-baseline.py -t http://127.0.0.1:8080 -r zap-baseline.html
\`\`\`

No Docker Desktop para Windows/macOS, a forma de acessar a aplicação do host é diferente; usar o endereço de host documentado para essa plataforma. Se o Codespace não disponibilizar Docker, executar o scan no runner do GitHub Actions ou usar o ZAP Desktop fora dele.

### GitHub Actions

Começar com workflow separado, manual (\`workflow_dispatch\`) ou agendado. Guardar o relatório como artifact com retenção curta. Revisar alertas e estabelecer uma baseline antes de tornar o job bloqueante.

O Full Scan executa análise ativa. Usá-lo apenas contra ambiente descartável ou alvo próprio explicitamente autorizado; nunca apontar scans ativos para sistemas de terceiros ou produção sem autorização formal.

Referências:

- https://www.zaproxy.org/docs/docker/baseline-scan/
- https://www.zaproxy.org/docs/docker/

## 12. k6 — complementar para desempenho

### Para que serve

Simula usuários virtuais e mede latência, taxa de requisições e erros sob uma carga definida. Não é necessário para cada PR; é mais útil antes de releases ou quando houver requisito de desempenho.

### Instalação e uso local

Instalar o CLI conforme o sistema operacional:

- https://grafana.com/docs/k6/latest/set-up/install-k6/

Criar scripts versionados, por exemplo em \`tests/performance/\`, e executar:

\`\`\`bash
k6 run tests/performance/smoke.js
\`\`\`

Começar com carga pequena e ambiente isolado. Definir metas (por exemplo, limites de latência e taxa de erro) antes de interpretar o resultado. Não executar carga alta contra produção ou serviços externos sem autorização e janela combinada.

### GitHub Actions e VS Code

O k6 pode ser instalado no runner por Action oficial de setup/execução ou executado em container. No começo, manter o workflow manual/agendado, não em toda PR. Não é necessária extensão para usar o CLI; há suporte de edição/intellisense documentado pelo Grafana.

Referências:

- https://grafana.com/docs/k6/latest/
- https://github.com/grafana/setup-k6-action

## 13. Extensões úteis do VS Code

As extensões melhoram a experiência no editor; elas não substituem o comando oficial no terminal nem o CI.

| Extensão | ID | Uso | Obrigatória? |
|---|---|---|---|
| Playwright Test for VS Code | \`ms-playwright.playwright\` | Explorar, executar e depurar testes Playwright Test | Não; recomendada se adotarmos o runner |
| Aqua Trivy | \`AquaSecurityOfficial.trivy-vulnerability-scanner\` | Visualizar achados Trivy no editor; requer binário Trivy | Não |
| PHP Intelephense | \`bmewburn.vscode-intelephense-client\` | IntelliSense e diagnósticos PHP; recursos básicos gratuitos e opções premium pagas | Não; útil no desenvolvimento |
| SonarQube for IDE | \`sonarsource.sonarlint-vscode\` | Feedback local de regras de qualidade e segurança | Não; complementar à análise já existente |

Não precisamos de extensão específica para PHPUnit, PHPStan, Composer Audit, axe-core, ZAP ou k6. Todos podem ser executados pelo terminal integrado e automatizados no GitHub Actions.

## 14. O que roda no GitHub Actions

| Camada | Frequência inicial | Como integrar |
|---|---|---|
| Foundation atual | Cada PR / eventos configurados | Manter \`ci.yml\` |
| E2E atual | Cada PR / eventos configurados | Manter \`playwright-e2e.yml\` |
| PHPUnit | Cada PR, depois da adoção | Job PHP separado |
| PHPStan | Cada PR, depois da linha de base | Job PHP separado |
| Composer Audit | Cada PR, quando houver lockfile | Job Composer separado |
| Trivy | Cada PR em modo informativo inicialmente | Job de segurança separado |
| axe-core | Cada PR depois da integração Playwright | Dentro da suíte de navegador |
| ZAP Baseline | Manual/agendado inicialmente | Workflow separado e alvo efêmero |
| k6 | Manual/agendado inicialmente | Workflow separado e ambiente de carga isolado |

A integração deve preservar os checks atuais. Novos jobs devem começar em modo informativo quando existir risco de alertas não triados; torná-los obrigatórios somente depois de validar estabilidade, escopo e critérios de bloqueio.

### Custo do GitHub Actions

Este repositório é público. O uso de runners GitHub-hosted padrão em repositórios públicos é gratuito; larger runners são cobrados. Artefatos e caches continuam sujeitos a limites de armazenamento/retenção. Em repositórios privados, os minutos e armazenamento dependem da cota do plano.

Documentação: https://docs.github.com/en/billing/concepts/product-billing/github-actions

## 15. Ordem de adoção

1. **Preservar e entender a suíte atual:** corrigir e estabilizar os fluxos Playwright existentes nos três navegadores.
2. **Laboratório Playwright Test Agents:** avaliar o runner \`@playwright/test\` e os agentes em branch separada, sem substituir o fluxo atual antes da comparação.
3. **Decidir a gestão de dependências PHP:** introduzir Composer de forma explícita; depois adicionar PHPUnit 11.5, PHPStan e Composer Audit.
4. **Adicionar Trivy:** começar com relatórios informativos, triagem e política de exceções documentada.
5. **Adicionar axe-core:** executar nas telas e estados prioritários junto com Playwright.
6. **ZAP Baseline:** workflow manual/agendado contra ambiente isolado.
7. **k6:** somente quando houver endpoints críticos e metas de desempenho definidas.

## 16. Critérios mínimos para considerar a adoção concluída

- A ferramenta tem versão controlada e instrução de execução reproduzível.
- O resultado local pode ser repetido no GitHub Actions.
- Testes usam fixtures e dados descartáveis.
- Segredos e dados pessoais não aparecem em logs, screenshots ou artifacts.
- Alertas têm triagem, justificativa e responsável; não são ignorados para deixar o CI verde.
- Novos jobs não substituem nem removem verificações anteriores sem revisão.
- Relatórios têm retenção adequada e não armazenam dados sensíveis.
- A documentação do projeto registra o que foi realmente integrado, separando planejado de concluído.
