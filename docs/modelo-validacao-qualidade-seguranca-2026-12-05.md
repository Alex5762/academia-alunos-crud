# Modelo de validação de qualidade e segurança

**Status:** padrão adotado; implantação gradual em andamento  
**Última atualização:** 05/12/2026  
**Escopo inicial:** FitControl, Checkin Offline e Cidadão RAG

## 1. Objetivo

Adotar um processo repetível de validação para os projetos do portfólio, combinando:

1. **CI existente no GitHub Actions:** verificações automatizadas de código, banco e integração.
2. **Playwright:** testes de fluxos de usuário pela interface do navegador.
3. **SonarQube Cloud:** análise estática de código, segurança e manutenibilidade.
4. **Validação operacional/manual:** confirmação de pontos que a CI não comprova no ambiente local ou de destino.

As ferramentas são complementares. Um CI verde, uma análise Sonar sem bloqueios ou uma suíte Playwright aprovada não provam isoladamente que o sistema esteja livre de defeitos ou vulnerabilidades.

## 2. Modelo de validação

| Camada | Ferramenta | O que valida | O que não substitui |
|---|---|---|---|
| Qualidade básica | GitHub Actions | Sintaxe, testes unitários e regras do projeto | Testes de interface completos |
| Banco e integração | GitHub Actions + MySQL/MariaDB efêmeros | Migrations em bancos descartáveis, persistência, transações, concorrência e endpoints HTTP | Homologação no banco local/de destino |
| Fluxos de usuário | Playwright | Login, formulários, navegação, operações e comportamento em navegadores | Revisão de código e auditoria de segurança |
| Análise estática | SonarQube Cloud | Bugs potenciais, vulnerabilidades, code smells, hotspots, riscos de dependências e duplicação | Execução real dos fluxos do sistema |
| Aceite operacional | Revisão manual | XAMPP, dispositivo/navegador físico, exportações e procedimentos de implantação | Cobertura automatizada recorrente |

### Fluxo esperado para uma Pull Request

1. A PR é aberta ou recebe um novo commit.
2. Os jobs de CI existentes executam sem perder suas verificações atuais.
3. Playwright inicia o sistema em ambiente isolado, com dados fictícios e descartáveis, e executa os fluxos E2E.
4. SonarQube Cloud analisa o código da branch/PR e publica o resultado.
5. O responsável revisa falhas e apontamentos, corrige o que for confirmado e repete a validação.
6. O merge só é liberado depois dos checks obrigatórios aprovados e da revisão da PR.

**Política de integração:** começar com os novos checks em modo de observação. Torná-los obrigatórios para merge somente depois de validar a configuração, estabelecer a linha de base e confirmar que os resultados são estáveis. Não remover nem substituir checks existentes sem revisão explícita.

## 3. Regras de segurança e operação

- Executar testes de banco somente em serviços efêmeros da CI. Nunca apontar testes destrutivos para o XAMPP de uso, banco persistente ou produção.
- Usar dados fictícios nos testes automatizados.
- Não registrar senhas, tokens, cookies de sessão ou dados pessoais em arquivos, relatórios, screenshots ou logs.
- Guardar credenciais do SonarQube Cloud somente nos GitHub Actions Secrets ou em mecanismo secretless oficialmente suportado e configurado. Nunca versionar o valor de um token.
- Manter permissões dos workflows no menor nível necessário.
- Fixar Actions de terceiros por SHA completo, registrando a versão/tag correspondente em comentário e atualizando a referência somente após revisão.
- Não executar código de pull requests não confiáveis em workflows que tenham acesso a segredos.
- Não tratar hotspots revisados como sinônimo de ausência de vulnerabilidades.
- Não interpretar ausência de dado de cobertura como 0% de cobertura. O indicador precisa de relatório de cobertura configurado e importado.
- Não aplicar correções sugeridas pelo SonarQube automaticamente. Cada apontamento deve ser aberto, entendido e comparado com o código atual antes de qualquer correção.

## 4. Playwright: padrão de testes de navegador

### Responsabilidade

Playwright automatiza navegadores e verifica comportamento observável do sistema. É a camada indicada para caminhos críticos que uma pessoa percorre.

### Cobertura mínima recomendada

- Login válido e inválido, logout e controle de acesso.
- Navegação entre telas principais.
- Formulários: validação, envio e mensagens de sucesso/erro.
- Fluxos críticos de criação, edição, consulta e inativação/cancelamento.
- Estados vazios e filtros.
- Responsividade em larguras representativas de desktop e mobile.
- Acessibilidade básica de interação: rótulos, foco visível e navegação por teclado.
- Downloads/exports, quando existirem.
- Ausência de erros JavaScript não tratados durante os fluxos críticos.

Os cenários devem validar resultados e efeitos persistidos, não apenas confirmar que uma página abriu ou que um botão existe.

### Regras de implementação

- Usar banco efêmero e fixtures determinísticas por execução.
- Isolar dados por teste/navegador para evitar colisões em execução paralela.
- Não depender de dados pessoais nem de estado deixado por execução anterior.
- Salvar relatório, screenshots, traces ou logs de falha como artefatos de CI, com retenção limitada.
- Fixar a versão do pacote Playwright e a versão compatível da imagem/runtime do navegador.
- Em CI, priorizar estabilidade e reprodutibilidade; controlar paralelismo e timeouts.
- Começar pelos fluxos críticos e ampliar a matriz de navegadores conforme custo e estabilidade.

Referências oficiais:
- [Playwright — Continuous Integration](https://playwright.dev/docs/ci)
- [Playwright — Setting up CI](https://playwright.dev/docs/ci-intro)
- [Playwright — Installation](https://playwright.dev/docs/intro)

## 5. SonarQube Cloud: padrão de análise estática

### Responsabilidade

SonarQube Cloud analisa o código e organiza apontamentos por dimensões como Security, Reliability e Maintainability, além de mostrar Security Hotspots, riscos de dependências, duplicação e cobertura quando um relatório compatível é fornecido.

Um item classificado como issue precisa de análise. Severidade e categoria não substituem a avaliação do contexto e do impacto real.

### Método de análise: decisão obrigatória por projeto

O SonarQube Cloud oferece análise automática e análise baseada em CI. Elas **não devem ser executadas simultaneamente para o mesmo projeto**: quando a análise automática está ativa, uma tentativa de executar SonarScanner no mesmo projeto pode falhar a pipeline.

Antes de adicionar o scanner ao GitHub Actions de cada projeto:

1. Abrir o projeto no SonarQube Cloud.
2. Conferir **Administration → Analysis Method**.
3. Registrar qual método está ativo.
4. Se a decisão for usar GitHub Actions/CI-based analysis, desativar a análise automática conforme a documentação oficial antes de executar SonarScanner.
5. Guardar os identificadores corretos da organização e do projeto; não presumir project key pelo nome do repositório.

Para Checkin Offline, a importação inicial mostrou TypeScript e PL/SQL. A documentação atual do SonarQube Cloud lista PL/SQL entre as linguagens não suportadas pela análise automática; portanto, esse projeto deve usar análise baseada em CI se PL/SQL fizer parte do escopo que precisa ser analisado.

### Integração com GitHub Actions

O plano é adicionar a análise Sonar ao CI de cada repositório, com eventos de push na branch principal e pull requests. A configuração precisa:

- Fazer checkout com histórico completo (fetch-depth: 0) quando exigido pela análise de branches/PR.
- Executar a SonarQube Scan GitHub Action oficial, com versão e SHA revisados.
- Fornecer autenticação somente por secret do GitHub ou opção secretless oficialmente suportada.
- Informar organization key e project key corretos.
- Manter escopo de análise adequado para código-fonte e testes.
- Configurar importação de cobertura apenas quando houver relatório real e válido.
- Publicar o resultado na PR e acompanhar o Quality Gate.

O Quality Gate pode ser reportado como check do GitHub. Depois de validar alguns ciclos, podemos incluí-lo nas regras de proteção da branch principal. Não tornar esse check obrigatório antes da configuração e da linha de base estarem verificadas.

Referências oficiais:
- [SonarQube Cloud — Getting started with GitHub](https://docs.sonarsource.com/sonarqube-cloud/getting-started/github)
- [SonarQube Cloud — GitHub Actions](https://docs.sonarsource.com/sonarqube-cloud/analyzing-source-code/ci-based-analysis/github-actions-for-sonarcloud)
- [SonarQube Cloud — conflito entre análise automática e baseada em CI](https://docs.sonarsource.com/sonarqube-cloud/analyzing-source-code/ci-based-analysis/overview-of-integrated-cis)
- [SonarQube Cloud — Quality Gates](https://docs.sonarsource.com/sonarqube-cloud/standards/managing-quality-gates/introduction-to-quality-gates)
- [SonarQube Cloud — integração com GitHub e checks de PR](https://docs.sonarsource.com/sonarqube-cloud/managing-your-projects/administering-your-projects/devops-platform-integration/github)

## 6. Estado atual do FitControl

Repositório: [Alex5762/academia-alunos-crud](https://github.com/Alex5762/academia-alunos-crud)

### CI já existente na main

A branch main contém **.github/workflows/ci.yml**, com jobs de qualidade/sintaxe PHP, bancos MySQL 8.0 e MariaDB 10.11, validação do Bloco 02, integração HTTP, proteção do webroot, migrations e domínio do Bloco 03.

Na auditoria de 05/12/2026, o arquivo `.github/workflows/ci.yml` da `main` não continha job SonarScanner nem job Playwright. A publicação do check SonarCloud nas PRs ocorre pela integração do aplicativo SonarCloud com o GitHub, registrada na seção 11; isso não equivale a um job SonarScanner no YAML. As verificações de CI existentes devem ser preservadas.

### Playwright já encontrado, mas fora da main

Na branch **feat/dashboard-portfolio**, associada à PR #1 (Draft), foram encontrados:

- **tests/browser-compatibility.mjs**
- **tests/capture-screenshots.mjs**
- Um job **php-and-mysql** no workflow dessa branch.
- Execução dos engines Chromium, Firefox e WebKit.
- Inicialização de MySQL de CI e carga de registros fictícios antes dos testes.
- Verificações de login, dashboard, responsividade, frequência/check-ins, financeiro, relatórios/links CSV, gestão de horários com cadastro/edição/inativação, validação de formulário, tema, estados vazios, perfil do aluno, cabeçalhos CSP e erros de página.

A implementação encontrada importa a biblioteca Playwright diretamente e usa verificações/assertivas próprias do script. Não foi confirmado o uso do runner **@playwright/test**. Portanto, documentar como **automação de navegador com Playwright**, sem pressupor que já seja uma suíte baseada em **npx playwright test**.

A PR #1 permanece Draft e sua branch apresenta divergência histórica relevante em relação à main. Não mesclar a PR nem copiar seu workflow inteiro sem revisão. A abordagem segura é extrair os testes e o job necessários em uma branch nova baseada na main atual, adaptar dependências/fixtures e validar o diff isoladamente.

### SonarQube Cloud — primeira análise

O projeto **academia-alunos-crud** foi importado na organização SonarQube Cloud **alex5762**. O painel de 05/12/2026 mostrou aproximadamente 14 mil linhas analisadas e estes indicadores iniciais:

| Indicador exibido | Resultado |
|---|---:|
| Security | 8 |
| Reliability | 5 |
| Maintainability | 4 |
| Security Hotspots Reviewed | 100% |
| Dependency risks | A (0) |
| Duplications | 4,2% |
| Coverage | Sem dado exibido |
| Quality Gate | Not computed |

A lista de Issues mostrou 13 apontamentos. O snapshot visual identificou:
- Sete ocorrências High de **Use full commit SHA for this dependency** em **.github/workflows/ci.yml**.
- Um apontamento High em **tests/webroot-protection.sh** recomendando usar **[** em vez de **test**.
- Um apontamento de confiabilidade Medium e manutenibilidade Low para **autofocus** em **login.php**.
- Três apontamentos de confiabilidade Medium e manutenibilidade Low para **tabindex** em **planos.php**, **revisoes-legado.php** e **usuarios.php**.
- Um apontamento Security Low em **funcoes.php** sobre criação de cookie sem a flag **Secure**.

Os caminhos/linhas podem mudar conforme o código evolui. Cada issue deve ser aberta no SonarQube e comparada com o código atual antes de qualquer correção. Em especial, a flag Secure depende do contexto HTTPS e do ambiente; não aplicar mudança cega.

A análise inicial ainda não foi integrada ao CI. O método de análise, project key, cobertura e configuração final do Quality Gate precisam ser confirmados no painel antes da integração.

## 7. Estado inicial dos três projetos no SonarQube Cloud

Foram importados três projetos em 05/12/2026:

| Projeto | Visibilidade exibida | Linhas aproximadas | Security | Reliability | Maintainability | Riscos de dependências | Duplicação |
|---|---|---:|---:|---:|---:|---:|---:|
| academia-alunos-crud (FitControl) | Public | 14 mil | 8 | 5 | 4 | A (0) | 4,2% |
| checkin-offline | Private | 28 mil | 10 | 20 | 0 | C (14) | 2,1% |
| cidadao-rag | Public | 4,3 mil | 15 | 4 | 1 | B (8) | 0,0% |

Nos três cartões, o Quality Gate aparecia como **Not computed** e Coverage sem valor. Esses números são um retrato visual inicial, não uma validação final nem prova de vulnerabilidades exploráveis.

### Observações de importação

- O acesso do aplicativo GitHub do SonarQube Cloud foi autorizado para todos os repositórios, por decisão do responsável, para permitir usar a ferramenta em outros projetos futuramente.
- A tela de seleção importou exatamente os três projetos listados acima.
- Na tela de seleção, a opção **Automatically import new GitHub repositories** aparecia marcada. Confirmar posteriormente se ela deve permanecer ativa; essa opção é separada da seleção inicial dos três projetos e pode importar novos repositórios da conta no futuro.
- A visibilidade Public/Private mostrada no SonarQube deve continuar alinhada à política de visibilidade desejada no GitHub. Não mudar visibilidade de repositórios como parte desta implantação.

## 8. Plano de implantação

### Fase A — concluir a linha de base
- [x] Corrigir as sete referências `shivammathur/setup-php@v2`, fixadas ao SHA completo verificado na PR #15, e habilitar Dependabot semanal para GitHub Actions.
- [x] Remover `autofocus` de `login.php` e ajustar o teste shell em `tests/webroot-protection.sh` para usar `[[ ... ]]`, conforme a PR #16.
- [ ] Revisar separadamente as referências `actions/checkout@v4`; elas não foram alteradas na PR #15. Confirmar versão e SHA antes de decidir qualquer atualização.
- [ ] Validar por teclado o uso de `tabindex="0"` nos contêineres com rolagem horizontal e concluir a revisão do hotspot de cookie `Secure`, considerando HTTPS, XAMPP e eventual proxy confiável.
- [ ] Registrar os project keys e o método de análise ativo para cada projeto.
- [ ] Confirmar se a importação automática de novos repositórios deve permanecer ativa.
- [ ] Definir a linha de base do Quality Gate por projeto e acompanhar novos ciclos antes de tornar checks obrigatórios.

### Fase B — incorporar Playwright ao FitControl
- [ ] Comparar os scripts da branch antiga com a main atual.
- [ ] Criar branch de implementação a partir da main atual.
- [ ] Portar apenas o harness de navegador e os cenários necessários, sem trazer o histórico/escopo completo da PR #1.
- [ ] Garantir banco MySQL efêmero e fixtures fictícias, execução independente e cleanup.
- [ ] Executar Chromium, Firefox e WebKit; publicar relatório/artefatos úteis de falha.
- [ ] Confirmar que o CI existente continua verde.

### Fase C — integrar SonarQube Cloud ao FitControl
- [ ] Verificar e selecionar CI-based analysis ou manter automatic analysis; nunca habilitar ambos ao mesmo tempo.
- [ ] Se CI-based: configurar SonarScanner oficial, keys corretas e autenticação segura.
- [ ] Executar em push da main e eventos de PR.
- [ ] Confirmar decoração da PR, resultado do Quality Gate e tratamento de segredos.
- [ ] Considerar importação de cobertura apenas quando houver relatório válido.

### Fase D — replicar com adaptação
- [ ] Auditar Checkin Offline antes de escolher o modelo Playwright e configurar análise Sonar CI-based (PL/SQL requer atenção).
- [ ] Auditar Cidadão RAG; testes de UI com Playwright não substituem testes de qualidade das respostas RAG/LLM.
- [ ] Replicar somente padrões úteis, mantendo workflows e suites adequados a cada stack.

### Fase E — tornar gates obrigatórios
- [ ] Observar múltiplos ciclos de CI/PR e corrigir falsos positivos ou instabilidades.
- [ ] Definir checks obrigatórios e regras de branch protection/ruleset somente após validação.
- [ ] Atualizar este documento com resultados reais, versões e decisões.

## 9. Retomada em outro chat

Para continuar sem reconstruir o histórico:

1. Ler este documento primeiro.
2. Consultar a `main`, a PR #14 e as demais PRs relevantes antes de qualquer alteração.
3. Considerar as PRs #16 e #15 mescladas; a PR #14 é a documentação deste padrão e não deve ser mesclada sem revisão/aprovação explícita.
4. Não presumir que Playwright esteja integrado à `main`. O SonarCloud já publica checks nas PRs pela integração com o GitHub, mas ainda não há job SonarScanner no workflow YAML.
5. Retomar somente os itens ainda pendentes da Fase A que afetem a implantação e, em seguida, avançar para a Fase B (Playwright). Não repetir correções concluídas nas PRs #15 e #16.
6. Para código/workflow, criar branch isolada a partir da `main` mais recente, comparar o diff, executar CI e abrir PR Draft.
7. Não fazer merge, executar migrations no XAMPP ou alterar dados/segredos sem autorização explícita.

**Prompt de retomada:** “Continue a implantação do modelo de validação documentado em `docs/modelo-validacao-qualidade-seguranca-2026-12-05.md` no repositório `Alex5762/academia-alunos-crud`. Primeiro confirme o estado atual da `main`, da PR #14, das PRs #15/#16 e da PR #1. Considere #15 e #16 mescladas e #14 ainda em revisão. Não repita correções já concluídas. Confirme as pendências restantes da Fase A e prepare a Fase B para incorporar Playwright em uma branch nova baseada na `main` atual. Preserve o CI existente e não faça merge nem execute migrations locais sem autorização.”

## 10. Referências e limites

Este documento registra o estado observado em 05/12/2026 e decisões de processo. Números do SonarQube são snapshots e podem mudar em novas análises. Confirmar sempre a interface/documentação atual antes de copiar versões de Actions, imagens Docker ou parâmetros.

Documentação oficial:
- [SonarQube Cloud — Getting started with GitHub](https://docs.sonarsource.com/sonarqube-cloud/getting-started/github)
- [SonarQube Cloud — GitHub Actions](https://docs.sonarsource.com/sonarqube-cloud/analyzing-source-code/ci-based-analysis/github-actions-for-sonarcloud)
- [SonarQube Cloud — análise automática e baseada em CI](https://docs.sonarsource.com/sonarqube-cloud/analyzing-source-code/ci-based-analysis/overview-of-integrated-cis)
- [SonarQube Cloud — Quality Gates](https://docs.sonarsource.com/sonarqube-cloud/standards/managing-quality-gates/introduction-to-quality-gates)
- [SonarQube Cloud — integração com GitHub e checks de PR](https://docs.sonarsource.com/sonarqube-cloud/managing-your-projects/administering-your-projects/devops-platform-integration/github)


## 11. Atualização de execução — 05/12/2026

### SonarCloud já está publicando resultados nas Pull Requests

Após a importação dos projetos, o GitHub recebeu o check **SonarCloud Code Analysis** e comentários do aplicativo SonarQube Cloud nas PRs #14 e #15.

Resultados registrados pelo bot:
- PR #14 (documentação): **Quality Gate passed**, 0 New issues, 0 Accepted issues, 0 New dependency risks e 0 Security Hotspots no código novo.
- PR #15 (pin do setup-php): **Quality Gate passed**, 0 New issues, 0 Accepted issues, 0 New dependency risks e 0 Security Hotspots no código novo.
- O Sonar também exibiu 0,0% de Coverage e 0,0% de Duplication *on New Code* nessas PRs. Não interpretar esses indicadores de PR documental/YAML como cobertura global ou como comprovação de testes de aplicação.

Isso comprova que a análise SonarCloud já está chegando às Pull Requests pelo aplicativo GitHub. O workflow YAML da `main` não contém um job SonarScanner, mas isso não significa ausência de integração. **Não adicionar outro scanner ao GitHub Actions até conferir o método configurado em Administration → Analysis Method.** Evitar análise automática e CI-based duplicadas.

### Correção do apontamento de SHA completo

A PR #15, `security/pin-setup-php-action`, substituiu as sete referências `shivammathur/setup-php@v2` por SHA completo do commit assinado/verificado da release `v2.40.0` (`eb7c497e18156a6bbabfef1d3a82760b9eda3962`) e acrescentou Dependabot semanal para GitHub Actions.

- GitHub Actions: 12/12 jobs aprovados.
- SonarCloud Quality Gate: Passed.
- No momento desse registro histórico, a PR #15 ainda estava em Draft e sem merge. O resultado posterior da integração está consolidado na seção 15.
- As referências `actions/checkout@v4` não foram alteradas nesta correção; tratá-las separadamente após confirmar versões e SHAs.

### Disposição inicial dos apontamentos remanescentes

- `login.php` — remover `autofocus` é uma correção planejada, pois o foco automático pode deslocar o contexto do usuário ao abrir a página.
- `tests/webroot-protection.sh` — substituir a expressão `test -f` apontada pelo Sonar por `[ -f ... ]`, preservando a mesma condição.
- `planos.php`, `revisoes-legado.php`, `usuarios.php` — os três `tabindex="0"` estão em contêineres de tabelas com rolagem horizontal. Não remover sem validar teclado: o foco no contêiner pode permitir que usuários de teclado rolem o conteúdo que não cabe na área visível. Registrar como decisão pendente de validação de acessibilidade, não como correção concluída nem como vulnerabilidade confirmada. Avaliar adicionar semântica de região nomeada e testar a rolagem por teclado; se mantido, documentar a justificativa e tratar o apontamento no Sonar após revisão.
- `funcoes.php` — o hotspot da flag `Secure` é dependente do transporte: a configuração habilita a flag em HTTPS e a desabilita em HTTP para permitir o ambiente local XAMPP. Não aplicar `Secure=true` indiscriminadamente sem tratar o ambiente local. Antes de qualquer uso em produção, exigir HTTPS na borda e validar que a aplicação detecta corretamente HTTPS atrás do proxy confiável; realizar a revisão formal do Security Hotspot no Sonar.



## 12. Atualização de execução — PR #16

**PR:** [#16 — quality: remove autofocus and modernize shell test](https://github.com/Alex5762/academia-alunos-crud/pull/16)

- GitHub Actions: 12/12 jobs concluídos com sucesso no HEAD `4869a7156869a754f804f30366eb6df2f3d32019`.
- SonarCloud: Quality Gate **Failed**.
- Condição reprovada: **Maintainability Rating on New Code = B**, enquanto o gate exige A.
- No momento desse registro histórico, a PR #16 continuava em Draft e ainda não havia sido mesclada. O resultado posterior da integração está consolidado nas seções 13 e 15.
- Não há falha funcional indicada pela matriz de CI; isso não elimina a reprovação estática.

O rating de manutenibilidade é calculado com base na relação entre esforço técnico estimado para corrigir issues de manutenibilidade e tamanho do código analisado. A escala padrão documentada classifica A até 5% e B de 5% a menos de 10%. Portanto, uma alteração pequena pode receber B por causa de um único issue; o rating sozinho não identifica qual regra/linha causou o resultado.

### Investigação pendente

- [ ] Abrir o link **B Maintainability Rating on New Code** no comentário/check do SonarCloud da PR #16.
- [ ] Identificar issue key, regra, arquivo, linha, esforço de remediação e trecho afetado.
- [ ] Confirmar se o apontamento foi introduzido pela remoção de `autofocus`, pela alteração do shell ou por outra linha contabilizada como new code.
- [ ] Corrigir somente a causa confirmada e reexecutar CI + SonarCloud.
- [ ] Não alterar o Quality Gate nem marcar issue como aceito apenas para obter status verde.

Acesso direto à análise: [SonarQube Cloud — PR #16](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=16).



### Evidência visual complementar — painel SonarCloud da PR #16

Captura enviada em 05/12/2026:
- O resumo mostra **0 New Lines of Code**.
- O painel mostra **New Issues: —** e **Accepted issues: —** (sem contagens apresentadas).
- A condição reprovada permanece **Maintainability Rating B**, exigência A.
- Coverage não está disponível porque a análise atual é automática; o próprio painel orienta configurar análise baseada em CI para obter cobertura.
- Duplications também aparece sem valor.

A nota B não equivale, por si só, a um code smell novo identificado. A classificação de manutenibilidade é baseada no technical debt ratio, não apenas na contagem de New Issues. O painel atual não expõe a issue, regra ou linha responsável. Portanto, não atribuir a reprovação a `autofocus` ou ao teste shell sem evidência.

**Próxima investigação:** abrir a condição **Maintainability Rating** no resumo da PR e consultar a visão de métricas/Issues filtrada por new code. Confirmar também por que o SonarCloud detectou zero linhas novas apesar das alterações listadas pelo GitHub. Não alterar código nem relaxar o Quality Gate até esclarecer a divergência.


## 13. Resultado final da PR #16 — 05/12/2026

**PR:** [#16 — quality: remove autofocus and modernize shell test](https://github.com/Alex5762/academia-alunos-crud/pull/16)  
**Commit validado:** `c7312d21dccb4fc1286c799b5204e8e427d29748`

A investigação visual no SonarCloud encontrou um único Code Smell em `tests/webroot-protection.sh`, linha 23: recomendação para usar `[[ ... ]]` em vez de `[ ... ]` em testes condicionais Bash. A linha foi ajustada para:

```bash
[[ -f .git/config ]] || fail "O teste espera o checkout Git completo para validar o bloqueio de .git."
```

Resultado após a correção:
- GitHub Actions: **12/12 jobs aprovados**; workflow concluído com sucesso.
- SonarCloud: **Quality Gate Passed**.
- SonarCloud reportou 0 novos problemas, 0 novos riscos de dependência e 0 Security Hotspots novos.
- Naquele momento, a PR #16 ainda estava aberta em Draft. Posteriormente, foi revisada e mesclada; o estado final está registrado na seção 15.

Execução: [GitHub Actions run 47547484889](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47547484889).  
Análise: [SonarCloud — PR #16](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=16).

**Lição do caso:** não interpretar apenas o resumo do Quality Gate. Quando uma métrica falha sem indicar o motivo, abrir o filtro de Issues com período New Code e tipo Code Smell para localizar regra e linha antes de alterar o código.


## 14. Revalidação da PR #15 após sincronização com main — 05/12/2026

**PR:** [#15 — security: fixa versão do setup-php e habilita Dependabot](https://github.com/Alex5762/academia-alunos-crud/pull/15)

Após a integração da PR #16, a branch de segurança foi sincronizada com `main` por um commit de merge sem reescrever o histórico.

- Commit de sincronização: `9816382b2897802452eeb98111e1666349e973f2`.
- Base atualizada: `main` em `23d9dd579816c661bd142b6917b5aae99930bcdb`.
- GitHub Actions: 12/12 jobs concluídos com sucesso.
- Dependabot configuration check: sucesso.
- SonarCloud: Quality Gate Passed; 0 novos problemas, 0 novos riscos de dependência e 0 Security Hotspots novos.
- GitHub reporta a PR sem conflitos e sem commits atrás da base.

A referência usada para `shivammathur/setup-php` é o commit `eb7c497e18156a6bbabfef1d3a82760b9eda3962`, cujo commit upstream oficial tem a mensagem `Bump version to 2.40.0` e assinatura verificada pelo GitHub (`verified: true`).

Arquivos alterados pela PR: `.github/workflows/ci.yml` (sete referências do setup-php fixadas ao SHA) e `.github/dependabot.yml` (atualização semanal de GitHub Actions).

**Situação naquele momento:** tecnicamente validada e ainda aberta em Draft. Posteriormente, a PR #15 foi mesclada; o resultado final está registrado na seção 15.
Execução validada: [GitHub Actions run 47548077263](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47548077263).
Análise: [SonarCloud — PR #15](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=15).


## 15. Consolidação do estado atual — PRs #15, #16 e #14 — 05/12/2026

Esta seção substitui os estados provisórios registrados nas seções anteriores quando houver diferença entre o retrato histórico e a situação atual no GitHub.

### PR #16 — correções de qualidade

- Estado atual: **merged** e fechada.
- Commit de merge na `main`: `23d9dd579816c661bd142b6917b5aae99930bcdb`.
- Correções integradas: remoção de `autofocus` em `login.php` e ajuste da condição shell em `tests/webroot-protection.sh` para `[[ ... ]]`.
- Validação registrada: GitHub Actions 12/12 jobs aprovados e SonarCloud Quality Gate Passed.

### PR #15 — segurança e Dependabot

- Estado atual: **merged** e fechada.
- Commit de merge na `main`: `4a96185e4f1f5ae2504f8e68c3246ff139c9cfa2`.
- Integração: sete referências `shivammathur/setup-php` fixadas ao SHA completo verificado `eb7c497e18156a6bbabfef1d3a82760b9eda3962` e configuração semanal do Dependabot para GitHub Actions.
- Validação registrada antes do merge: GitHub Actions 12/12 jobs, Dependabot configuration check e SonarCloud Quality Gate aprovados.
- A referência `actions/checkout@v4` permaneceu sem alteração e deve ser avaliada separadamente, não sendo correto afirmar que todas as Actions já estão fixadas por SHA.

### PR #14 — documentação do modelo

- Estado atual: aberta, **Ready for Review**, ainda não mesclada.
- Branch: `docs/modelo-validacao-sonar-playwright`.
- Commit de sincronização com a `main`: `c0f999671369a99e37d8752fe832ba47ca70587c`.
- Base atual da PR: `4a96185e4f1f5ae2504f8e68c3246ff139c9cfa2`; branch sem commits atrás da `main`.
- GitHub Actions: execução [47548811503](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47548811503) concluída com sucesso; 12/12 jobs de CI aprovados.
- Checks no commit da PR: 14/14 concluídos com sucesso, incluindo SonarCloud Code Analysis e Dependabot.
- SonarCloud: Quality Gate Passed; 0 novos problemas, 0 problemas aceitos, 0 novos riscos de dependência e 0 Security Hotspots novos.
- O indicador de 0,0% Coverage on New Code nessa PR documental não representa cobertura global do projeto nem comprova cobertura de testes automatizados.

### Próximas ações confirmadas

1. Concluir a revisão documental desta PR #14 e obter aprovação explícita antes de mesclar.
2. Após a integração da documentação, preparar a Fase B em uma branch nova baseada na `main` atual para incorporar Playwright.
3. Tratar a PR #1 antiga apenas como fonte de referência: ela permanece Draft e sua branch tem divergência histórica muito grande em relação à `main`; não mesclar nem copiar seu workflow inteiro.
4. Manter como pendências de análise da Fase A as referências `actions/checkout@v4`, a validação de teclado dos `tabindex`, o hotspot do cookie `Secure`, os project keys/métodos de análise de cada projeto e a decisão sobre importação automática de novos repositórios.

**Regra de atualização:** novos resultados devem ser acrescentados como registros datados ou refletidos nesta consolidação, sem apagar as evidências históricas que explicam por que cada decisão foi tomada.


## 16. Consolidação após PRs #17 e #18 — 05/12/2026

Esta seção atualiza o plano mestre após a integração do Playwright E2E e da atualização do `actions/checkout`. Ela prevalece sobre os estados provisórios das Fases A, B e C quando houver divergência.

### Estado confirmado da main

- `main`: commit `6c20b91227f005966990b15c96a7ad6de96e50e7`.
- PR #18 — `test: add Playwright E2E browser validation`: **merged**; commit de merge `c5157a266464974d6bab9b0120f6ecb6b2314913`.
- PR #17 — `chore(deps): bump actions/checkout from 4 to 7`: **merged**; commit de merge `6c20b91227f005966990b15c96a7ad6de96e50e7`.
- CI da PR #17 antes do merge: 14/14 checks concluídos com sucesso, incluindo SonarCloud e os três navegadores.
- CI pós-merge da PR #17: 14/14 checks concluídos com sucesso no commit da `main`; workflows `CI - Foundation authentication and security` (run `47598898993`) e `Playwright E2E` (run `47598898946`) concluídos com sucesso.
- A branch `main` contém agora o workflow `.github/workflows/playwright-e2e.yml` e os testes `tests/e2e-fitcontrol.mjs` e `tests/provision-user.sh`.

### Playwright — Fase B concluída

O harness dedicado usa MySQL 8.0 efêmero, credencial E2E temporária gerada durante o workflow e instalações de Playwright com scripts de lifecycle desabilitados e versão exata.

Fluxos cobertos incluem sessão anônima e redirecionamento ao login, primeiro acesso/troca obrigatória de senha, login/logout, cadastro, validação de campo obrigatório, pesquisa/estado vazio, edição, inativação/reativação, filtros e responsividade em larguras de 390 px e 320 px.

Chromium, Firefox e WebKit passaram no workflow dedicado. Os dados são fictícios e isolados por navegador; nenhuma credencial de produção ou dado pessoal é usado.

**Limite:** a suíte automatizada não substitui a validação operacional no XAMPP, a revisão visual em dispositivo físico nem a homologação do banco local/de destino. Esses itens continuam pendentes.

### Dependências — atualização segura de actions/checkout

As oito referências de `actions/checkout` em `.github/workflows/ci.yml` passaram a usar o SHA completo `3d3c42e5aac5ba805825da76410c181273ba90b1`, acompanhado do comentário `# v7.0.1`.

O GitHub confirmou a assinatura do commit upstream como válida (`verified: true`). A alteração foi integrada pela PR #17 e validada no CI antes e depois do merge.

### SonarCloud — estado e limite da integração

- O check `SonarCloud Code Analysis` publicou resultado nas PRs e aprovou o Quality Gate da PR #17.
- A integração observada é a do aplicativo SonarCloud com GitHub; isso não comprova que exista um job SonarScanner no YAML da `main`.
- Não adicionar outro scanner nem mudar o método antes de verificar `Administration → Analysis Method` em cada projeto.
- A cobertura continua sem relatório válido configurado; o valor `0.0%` em análise de YAML/documentação não representa cobertura global dos testes.

### Atualização do plano de implantação

- **Fase A — linha de base:** correção das referências `shivammathur/setup-php`, Dependabot semanal, correção de autofocus/shell e pin de `actions/checkout` concluídos. Permanecem: validação acessível por teclado dos contêineres com `tabindex="0"`, revisão do hotspot de cookie `Secure` em HTTPS/proxy confiável, registro dos project keys/métodos de análise e decisão sobre importação automática de novos repositórios.
- **Fase B — Playwright no FitControl:** concluída e integrada à `main` pela PR #18.
- **Fase C — SonarQube Cloud:** o aplicativo já publica análise/checks nas PRs. A escolha entre análise automática e CI-based, a configuração de projeto/keys e a cobertura continuam condicionadas à inspeção do método ativo no painel; não duplicar a análise.
- **Fase D — replicação:** ainda não iniciada. Auditar separadamente Checkin Offline (incluindo PL/SQL) e Cidadão RAG (incluindo avaliação de retrieval/groundedness).
- **Fase E — gates obrigatórios:** ainda não iniciada. Só definir checks obrigatórios e endurecer branch protection após observar múltiplos ciclos estáveis e revisar os falsos positivos.

### Pull requests antigas ainda abertas

Na consulta de 05/12/2026, permaneciam abertas:
- PR #13 — checkpoint documental pós-PR #12, Draft; branch baseada em histórico anterior e divergente da `main`.
- PR #8 — checkpoint/plano antigo dos Blocos 02/03; branch muito atrás da `main`.
- PR #1 — dashboard/portfólio antigo, Draft e com escopo amplo; deve ser somente referência, sem merge em massa.

Não integrar essas PRs apenas porque estão abertas. Revisar cada diff contra o estado atual antes de decidir rebase, extração seletiva ou fechamento.

### Próxima sequência recomendada

1. Concluir as revisões pendentes de acessibilidade/teclado e do cookie `Secure`, sem aplicar correções cegas.
2. Conferir no painel SonarCloud os project keys e o método de análise ativo; registrar também a decisão sobre importação automática.
3. Planejar a validação operacional local com backup verificável e ambiente explicitamente identificado; não executar migrations no banco local/real sem preflight e autorização.
4. Iniciar a Fase D com auditoria específica de Checkin Offline e Cidadão RAG, sem copiar workflows indiscriminadamente.
5. Após ciclos estáveis, avaliar a Fase E e tornar gates obrigatórios gradualmente.

**Regra de segurança mantida:** nenhum merge de PR antiga, migration em banco persistente, alteração de segredo ou mudança de proteção da branch é autorizada por este registro.


## 17. Atualização de execução — 06/12/2026

### PR #20 — acessibilidade das regiões de rolagem

- Estado: **merged**.
- Commit integrado à `main`: `142432a714485b0a42709794f6863dca3fa1f84b`.
- Alterações: regiões acessíveis nomeadas para tabelas de planos, revisões legadas e funcionários; foco visível; rolagem horizontal por teclado com setas, Home e End.
- CI pré-merge: 12/12 jobs aprovados, Playwright E2E em Chromium, Firefox e WebKit aprovado e SonarCloud Quality Gate Passed.
- CI pós-merge: 12/12 jobs da CI Foundation e Playwright E2E concluídos com sucesso no commit da `main`.

### PR #21 — detecção HTTPS atrás de proxy confiável

- PR: [#21 — security: trust HTTPS forwarded headers only from configured proxies](https://github.com/Alex5762/academia-alunos-crud/pull/21).
- Estado registrado: aberta em Draft; **não mesclada**.
- Branch: `fix/security-session-cookie-trusted-proxy`.
- Commit com a implementação e os testes de segurança: `9a25334b0d1e54b23ceeefc294003618785ee83d`.
- HEAD registrado naquela atualização: `e6a781a4d8ecdce29518044be8781663e7b3273c` (referência histórica, posteriormente supersedida pela seção 19).
- Implementação: o HTTPS direto continua reconhecido pelo servidor; `X-Forwarded-Proto` só é considerado quando o endereço `REMOTE_ADDR` corresponde exatamente a um IP listado em `TRUSTED_PROXY_IPS`. Cabeçalhos ambíguos e origens não confiáveis são rejeitados.
- Compatibilidade: XAMPP local em HTTP não precisa definir `TRUSTED_PROXY_IPS`; em produção atrás de proxy, a lista de IPs deve ser configurada explicitamente e o proxy precisa sobrescrever o cabeçalho encaminhado.
- CI Foundation: **12/12 jobs aprovados** na última rodada, após a atualização documental ([run 1978](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47677999435)).
- Playwright: Chromium, Firefox e WebKit aprovados na última rodada ([run 23](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47677999455)).
- SonarCloud: Quality Gate Passed, 0 novos issues, 0 novos riscos de dependência e 0 novos Security Hotspots ([análise da PR #21](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=21)).
- A primeira execução de CI na PR encontrou uma referência de namespace gravada com barras duplicadas em `funcoes.php`; o lint identificou o erro, a chamada foi corrigida e a execução subsequente passou. O erro não foi integrado à `main`.

### Pendências remanescentes

1. Confirmar em implantação HTTPS real o atributo `Secure` do cookie e o endereço efetivo visto em `REMOTE_ADDR`.
2. Configurar `TRUSTED_PROXY_IPS` somente com os IPs exatos dos proxies que se conectam diretamente ao PHP e restringir o acesso direto à origem.
3. Fazer a revisão formal do hotspot histórico no painel SonarCloud. O indicador de zero hotspots novos na PR #21 não comprova, por si só, que o hotspot preexistente tenha sido revisado ou encerrado.
4. Manter a PR #21 em Draft até concluir a validação de implantação e a revisão humana; não realizar merge sem autorização explícita.

**Limite da evidência:** os testes automatizados validam a função de detecção com cenários simulados e toda a suíte do projeto. Eles não substituem a confirmação dos cabeçalhos e do cookie na infraestrutura HTTPS/proxy real.


## 18. Atualização de execução — validação final da PR #21 (06/12/2026)

### Ajuste de compatibilidade com a regra php:S2092

- Commit: `7944f1e3870bea53cf045f96ddce696e802ecbab` — `fix: expose secure session cookie flag to Sonar`.
- Em `funcoes.php`, a configuração do cookie foi expressa pela assinatura posicional: `session_set_cookie_params(0, '/', null, $requisicaoHttps, true)`.
- `SameSite=Lax` permanece explícito via `ini_set('session.cookie_samesite', 'Lax')`, antes de iniciar a sessão.
- A variável `$requisicaoHttps` continua derivada de HTTPS direto ou de `X-Forwarded-Proto` recebido de proxy explicitamente confiável. Não foi introduzido `Secure=true` incondicional.
- Motivo técnico: a implementação da regra PHP S2092 consulta o quarto argumento de `session_set_cookie_params()`; usar a assinatura posicional torna o argumento `secure` explícito para a análise estática. Referência: [CookiesSecureCheck.java](https://github.com/SonarSource/sonar-php/blob/master/php-checks/src/main/java/org/sonar/php/checks/CookiesSecureCheck.java) e [regra S2092](https://github.com/SonarSource/sonar-php/blob/master/php-checks/src/main/resources/org/sonar/l10n/php/rules/php/S2092.json).
- A regra S2092 consta no metadata atual do analisador como tipo `VULNERABILITY` e tag `former-hotspot`. Portanto, a métrica separada `0 Security Hotspots` não deve ser usada como prova de resolução desse issue.

### Validação do HEAD `7944f1e`

- CI Foundation: **12/12 jobs aprovados**, execução [#1980](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47687409336).
- Playwright E2E: **aprovado** em Chromium, Firefox e WebKit, execução [#25](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47687409342).
- SonarCloud da PR: **Quality Gate Passed**, 0 novos issues, 0 riscos novos de dependência e 0 novos Security Hotspots ([análise da PR #21](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=21)).
- As 14 verificações reportadas no HEAD atual terminaram com sucesso.

### Estado e limites da evidência

- PR #21 permanece aberta em Draft; não houve merge nem alteração na `main`.
- A `main` ainda contém a chamada anterior em array associativo; a correção está somente na branch da PR.
- O resultado de zero novos issues na análise da PR é evidência favorável, mas não substitui a consulta individual do issue histórico no painel do SonarCloud. O acesso automatizado disponível não expôs o status individual de `php:S2092`; não marcar como Safe/Accepted nem declarar o issue histórico encerrado com base apenas no Quality Gate.
- Após merge explicitamente autorizado, executar/confirmar uma nova análise da `main` e verificar diretamente se `php:S2092` não aparece mais em `funcoes.php`.
- Antes de produção, ainda confirmar o `REMOTE_ADDR` real, configurar apenas os IPs exatos em `TRUSTED_PROXY_IPS`, restringir o acesso direto à origem e conferir o cookie `Secure` em HTTPS real.

**Decisão:** implementação e validações automatizadas aprovadas; manter Draft até a revisão individual do issue histórico e a decisão explícita de merge. A validação HTTPS operacional permanece pendente de um ambiente real.


## 19. Revalidação da PR #21 no HEAD documental — 06/12/2026

**HEAD validado:** `ac8952e895bcf22103791cca0a8aeb975512c36c`  
**Base:** `main` em `142432a714485b0a42709794f6863dca3fa1f84b`.

Após o commit documental posterior à correção de `php:S2092`, os workflows foram executados novamente no HEAD acima:

- CI Foundation: **12/12 jobs aprovados**, execução [#47688055729](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47688055729).
- Playwright E2E: **aprovado** em Chromium, Firefox e WebKit, execução [#47688055684](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47688055684).
- SonarCloud: **Quality Gate Passed**, 0 novos issues, 0 accepted issues, 0 novos riscos de dependência e 0 novos Security Hotspots ([análise da PR #21](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=21)).
- GitHub: **14/14 checks concluídos com sucesso** no SHA `ac8952e895bcf22103791cca0a8aeb975512c36c`.

O valor de `0.0% Coverage on New Code` nesta análise não comprova cobertura global nem substitui um relatório de cobertura importado. A análise também não encerra automaticamente a issue histórica `php:S2092`.

### Situação após a revalidação

- PR #21 permanece aberta em Draft e sem merge.
- A branch continua baseada na `main` em `142432a714485b0a42709794f6863dca3fa1f84b`.
- A implementação e os testes automatizados passaram no HEAD mais recente.
- Permanecem pendentes a revisão individual da issue histórica `php:S2092` no painel SonarCloud e a confirmação operacional do cookie `Secure`, do `REMOTE_ADDR` e de `TRUSTED_PROXY_IPS` em infraestrutura HTTPS real.
- Não alterar a proteção da branch nem integrar a PR sem revisão e autorização explícitas.


## 20. Revisão final do diff e evidência do SonarCloud — 06/12/2026

### Estado da branch e revisão de escopo

- PR #21 continua aberta em Draft, sem merge.
- Branch: `fix/security-session-cookie-trusted-proxy`.
- HEAD antes deste registro: `ca8d4d85fc873dec9c21a295cea7242fb840805d`.
- Base: `main` em `142432a714485b0a42709794f6863dca3fa1f84b`.
- Comparação GitHub: **12 commits à frente, 0 atrás**, com merge base igual à `main`; nenhum conflito reportado.
- Os seis arquivos alterados permanecem dentro do escopo: workflow CI, README, este documento, `funcoes.php`, classe `RequestSecurityContext` e teste `request-security-context.php`.
- Revisão do diff: a detecção aceita HTTPS direto do servidor; só aceita `X-Forwarded-Proto: https` quando `REMOTE_ADDR` corresponde exatamente a um IP válido configurado em `TRUSTED_PROXY_IPS`; valores ambíguos e origens não confiáveis são rejeitados. A sessão conserva `HttpOnly` e `SameSite=Lax`, e o flag `Secure` acompanha o contexto HTTPS. Não foi identificado desvio de escopo na revisão dos seis arquivos.

### SonarCloud — conferência visual da branch

Captura fornecida pelo responsável em 06/12/2026, com a branch da PR #21 selecionada e filtros `Status: Open` e `Status: Confirmed` aplicados:

- A página exibiu **All issues: 0** e a mensagem **No Issues**.
- Portanto, não há issues abertas ou confirmadas exibidas na análise dessa branch, incluindo o apontamento de cookie `Secure` que aparecia na análise da `main`.
- A captura anterior da `main` ainda mostrava o issue em `funcoes.php`. Isso é consistente com a implementação corrigida ainda estar somente na PR #21.
- Esta evidência comprova a ausência de issues nos estados filtrados na branch; não deve ser confundida com a remoção do histórico da análise da `main`, nem com homologação em infraestrutura HTTPS real.

### Revalidação no HEAD `ca8d4d8`

Depois do registro documental anterior, o commit `ca8d4d85fc873dec9c21a295cea7242fb840805d` recebeu nova validação:

- CI Foundation: **12/12 jobs aprovados**, execução [#47689160951](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47689160951).
- Playwright E2E: **aprovado** em Chromium, Firefox e WebKit, execução [#47689160939](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47689160939).
- SonarCloud: check de análise concluído com sucesso; Quality Gate Passed.
- GitHub: **14/14 checks concluídos com sucesso** nesse HEAD.

### Pendências reais antes de produção

1. Em ambiente HTTPS real, confirmar o atributo `Secure` no cabeçalho `Set-Cookie` e o valor efetivo de `REMOTE_ADDR`.
2. Configurar `TRUSTED_PROXY_IPS` apenas com os endereços exatos dos proxies que se conectam diretamente ao PHP; garantir que o proxy sobrescreva `X-Forwarded-Proto` e restringir o acesso direto à origem.
3. Executar smoke test funcional no ambiente de implantação, sem usar dados reais em testes automatizados.

**Conclusão desta revisão:** escopo do diff revisado, branch sincronizada com a base e validações automatizadas aprovadas. A PR pode seguir para revisão humana/decisão de integração, mas ainda não representa homologação de produção. Manter sem merge até autorização explícita.


## 21. Consolidação do roadmap após PR #21 pronta para revisão — 06/12/2026

Esta seção é o estado de referência mais recente para a sequência das Fases A–E. As listas das seções anteriores preservam o planejamento e os registros históricos da época; quando houver divergência de status, esta consolidação prevalece.

### Estado das PRs e da linha principal

- PR #17 — atualização de `actions/checkout`: merged na `main`.
- PR #18 — automação E2E com Playwright: merged na `main`.
- PR #20 — acessibilidade das regiões de rolagem e operação por teclado: merged na `main`.
- PR #21 — confiança em proxy HTTPS e cookie de sessão: **Ready for review**, aberta, ainda não mesclada.
- `main` permanece em `142432a714485b0a42709794f6863dca3fa1f84b`; a branch da PR #21 está 13 commits à frente e 0 atrás.
- HEAD da PR #21: `bf6378b8d22e7ba6086879ae2fd43b6cec68ecff`; 14/14 checks aprovados (12 CI Foundation, Playwright Chromium/Firefox/WebKit e SonarCloud Quality Gate).

### Fase A — linha de base de qualidade e segurança

| Item | Estado atual |
|---|---|
| Fixar `shivammathur/setup-php` por SHA e configurar Dependabot | Concluído e integrado pela PR #15 |
| Corrigir referências de `actions/checkout` | Concluído e integrado pela PR #17 |
| Corrigir o uso de `autofocus` e o teste shell | Concluído e integrado pela PR #16 |
| Validar acessibilidade/teclado nos contêineres com rolagem | Concluído e integrado pela PR #20 |
| Corrigir detecção HTTPS, cookie `Secure` e confiança explícita em proxy | Implementado e validado na PR #21; aguarda integração |
| Confirmar project key e método de análise do FitControl | Concluído: `Alex5762_academia-alunos-crud`, organização `alex5762`, Automatic Analysis habilitada |
| Decidir a política organizacional de importação automática de novos repositórios | Trabalho transversal; não bloqueia o encerramento do FitControl |
| Registrar linha de base do Quality Gate do FitControl e observar ciclos estáveis | Parcial/concluído para o fluxo atual: SonarCloud publica check e a PR #21 recebeu Quality Gate Passed; a decisão de exigir gates será tratada no escopo do FitControl |
| Homologar cookie `Secure`, `REMOTE_ADDR` e `TRUSTED_PROXY_IPS` em HTTPS real | Pendente de ambiente de implantação |

**Leitura da Fase A:** no escopo do FitControl, as correções de código e automação estão praticamente consolidadas; o fechamento depende da decisão autorizada sobre a PR #21, da validação de todos os blocos funcionais e da auditoria final do próprio sistema. A configuração SonarCloud do FitControl está identificada. A homologação HTTPS real é uma pendência operacional pré-produção. A configuração SonarCloud dos demais repositórios e a política organizacional de importação automática pertencem ao trabalho transversal e não condicionam o encerramento deste projeto.

### Fase B — Playwright no FitControl

**Concluída e integrada pela PR #18.** O workflow dedicado executa cenários E2E em Chromium, Firefox e WebKit; não reabrir a antiga PR #1 nem copiar seu workflow amplo.

### Fase C — SonarQube Cloud no FitControl

- A integração do aplicativo SonarCloud já publica o check `SonarCloud Code Analysis` nas PRs do FitControl; a PR #21 recebeu Quality Gate Passed.
- Não adicionar SonarScanner ao YAML nem trocar método de análise antes de conferir `Administration → Analysis Method`. Análise automática e CI-based não devem ser duplicadas no mesmo projeto.
- Project key confirmado na tela **Project Information**: `Alex5762_academia-alunos-crud`.
- Organization key confirmada na mesma tela: `alex5762`.
- **Método de análise confirmado:** Automatic Analysis está habilitada na página **Project → Administration → Analysis Method**. A captura enviada mostra o controle ativado e informa que o SonarQube Cloud analisa automaticamente a branch padrão e os Pull Requests.
- Decisão para o FitControl: manter Automatic Analysis; não adicionar SonarScanner ao workflow nem habilitar CI-based Analysis em paralelo.
- A cobertura não está comprovada: `0.0% Coverage on New Code` no check documental não equivale a cobertura global. Só configurar importação quando houver relatório de cobertura real.
- A decisão sobre a importação automática de novos repositórios continua pendente.

### Fase D — replicação nos outros projetos

**Fora do caminho crítico de encerramento do FitControl.** Esta fase representa a iniciativa separada de reaproveitar o padrão de validação nos outros repositórios. Quando for iniciada, auditar individualmente Checkin Offline (PWA/API em TypeScript, PostgreSQL e Redis, com foco no funcionamento offline, sincronização e conflitos) e Cidadão RAG (com foco em retrieval/groundedness). Não copiar workflows indiscriminadamente. Nenhuma entrega desses projetos é pré-requisito para concluir o FitControl.

### Fase E — gates obrigatórios

**Pendente no escopo do FitControl.** Após estabilizar os ciclos do próprio repositório, definir os checks que devem ser obrigatórios para PRs do FitControl. Não esperar gates dos outros repositórios para concluir este projeto.

### Próxima sequência de trabalho — encerramento do FitControl

1. Obter a decisão explícita de integração da PR #21; Ready for review não é autorização de merge.
2. Após eventual integração autorizada, confirmar a análise da `main` e verificar novamente o apontamento do cookie.
3. Construir a matriz de rastreabilidade de **todos os blocos funcionais já implementados**: requisitos, testes unitários/integração, banco de dados, E2E aplicável, evidências CI e pendências conhecidas. Reexecutar ou complementar somente o que tiver lacunas.
4. Executar a validação integrada do FitControl e o checklist operacional/documental de encerramento.
5. Validar HTTPS operacional em ambiente real antes de declarar prontidão para produção; isso é distinto da conclusão do desenvolvimento e dos testes automatizados.
6. Encerrar formalmente o FitControl quando os critérios do próprio projeto estiverem satisfeitos.

### Trabalho transversal posterior — padrão para outros projetos

Depois do encerramento do FitControl, ou em uma iniciativa separada sem bloquear esse encerramento, adaptar o modelo de validação ao Checkin Offline e ao Cidadão RAG. A análise dos outros repositórios, seus project keys, métodos SonarCloud, Quality Gates e a política de importação automática não são dependências de conclusão do FitControl.

**Limites de autorização:** esta consolidação não autoriza merge, mudança de proteção de branch, alteração de segredos, execução de migrations em banco persistente ou implantação em produção.


### Evidência visual — configuração SonarCloud do FitControl (06/12/2026)

Capturas fornecidas pelo responsável:

**Project Information**
- Project key: `Alex5762_academia-alunos-crud`.
- Organization key: `alex5762`.

**Project → Administration → Analysis Method**
- Automatic Analysis: **habilitada**.
- A tela informa que o SonarQube Cloud analisa automaticamente a branch padrão e os Pull Requests.
- CI-based Analysis: disponível como alternativa, mas não selecionada.

**Decisão registrada:** manter Automatic Analysis no FitControl e não duplicar a análise adicionando SonarScanner ao GitHub Actions. Ainda falta confirmar o método e as chaves dos projetos Checkin Offline e Cidadão RAG.


## 22. Delimitação de escopo — encerramento do FitControl independente dos outros projetos (06/12/2026)

**Decisão de planejamento confirmada pelo responsável:** o objetivo imediato é concluir e validar integralmente o FitControl. A criação/replicação de um padrão de validação para Checkin Offline e Cidadão RAG é uma iniciativa transversal separada e não pode ser pré-requisito para o encerramento do FitControl.

### Caminho crítico do FitControl

O FitControl será considerado concluído somente após:
1. Resolver a PR #21 por decisão explícita de integração (sem inferir autorização a partir do estado Ready for review).
2. Consolidar a matriz de rastreabilidade de todos os blocos funcionais que já foram implementados, sem presumir que uma pipeline verde cobre automaticamente cada requisito.
3. Confirmar evidências para cada bloco: testes unitários, integração, banco/migrations em ambiente descartável, E2E quando aplicável, regressões e pendências conhecidas.
4. Realizar validação integrada do sistema, revisão de segurança/acessibilidade e auditoria final.
5. Documentar o aceite e as limitações operacionais restantes. A homologação HTTPS real é um requisito de prontidão operacional/produção, mas não deve ser confundida com a conclusão dos testes automatizados do repositório.

### Fora do caminho crítico

- Auditar e replicar CI, Playwright e SonarCloud no Checkin Offline.
- Auditar e adaptar as métricas de avaliação de retrieval/groundedness no Cidadão RAG.
- Definir a política organizacional de importação automática de novos repositórios no SonarCloud.
- Comparar e padronizar os métodos de análise SonarCloud dos três projetos.

Essas atividades pertencem à iniciativa de padrão transversal e podem começar depois que o FitControl estiver encerrado. Não adicionar como condição de aceite do FitControl.

### Regra de encerramento

**Nenhum outro repositório precisa estar concluído, integrado ou validado para que o FitControl seja encerrado.** O aceite será baseado exclusivamente no escopo, nos blocos implementados e nas evidências do próprio FitControl.
