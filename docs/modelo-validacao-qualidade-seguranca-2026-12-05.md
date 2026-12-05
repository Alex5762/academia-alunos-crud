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

Na auditoria de 05/12/2026, o workflow da main ainda não continha job SonarQube nem job Playwright. As verificações de CI existentes devem ser preservadas.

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
- [ ] Abrir e classificar as issues do FitControl, começando pelas sete referências de Actions sem SHA completo.
- [ ] Revisar cookie Secure, autofocus, tabindex e o teste shell.
- [ ] Registrar os project keys e o método de análise ativo para cada projeto.
- [ ] Confirmar se a importação automática de novos repositórios deve permanecer ativa.
- [ ] Definir como interpretar e acompanhar o Quality Gate inicial, sem bloquear merge prematuramente.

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
2. Consultar a main e as PRs abertas no GitHub antes de qualquer alteração.
3. Não presumir que Playwright ou SonarQube já estejam integrados à main.
4. Começar pela Fase A; não corrigir issues em massa.
5. Para código/workflow, criar branch isolada a partir da main mais recente, comparar o diff, executar CI e abrir PR Draft.
6. Não fazer merge, executar migrations no XAMPP ou alterar dados/segredos sem autorização explícita.

**Prompt de retomada:** “Continue a implantação do modelo de validação documentado em docs/modelo-validacao-qualidade-seguranca-2026-12-05.md no repositório Alex5762/academia-alunos-crud. Primeiro confirme o estado atual da main, PRs e CI. Siga as fases do documento sem presumir que Playwright ou SonarQube já estejam integrados à main. Preserve o CI existente, trabalhe em branches isoladas e não faça merge nem execute migrations locais sem autorização.”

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
- PR #15 permanece Draft, sem merge.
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
- A PR continua Draft e não foi mesclada.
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
- PR #16 permanece aberta, Draft e não mesclada até revisão/aprovação explícita.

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

**Situação:** tecnicamente validada; permanece aberta em Draft até autorização explícita para integração.
Execução validada: [GitHub Actions run 47548077263](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47548077263).
Análise: [SonarCloud — PR #15](https://sonarcloud.io/dashboard?id=Alex5762_academia-alunos-crud&pullRequest=15).
