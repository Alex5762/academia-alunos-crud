# Matriz de rastreabilidade e validação dos blocos — FitControl

**Data de referência:** 2026-12-06  
**Repositório:** [Alex5762/academia-alunos-crud](https://github.com/Alex5762/academia-alunos-crud)  
**Base funcional integrada (`main`):** `142432a714485b0a42709794f6863dca3fa1f84b`  
**HEAD de validação da PR #21:** `b3e43362f31912d9bab29449d8c8270c0e36ee32`

> Esta matriz considera como implementado no FitControl aquilo que está integrado na `main`. A PR #21 é uma correção transversal de segurança adicional: seus testes passam na branch, mas ela ainda não foi mesclada. Recursos em PRs Draft ou descritos como escopo futuro não são contabilizados como blocos concluídos.

## 1. Resumo executivo

| Bloco | Escopo funcional encontrado no código integrado | Evidência automatizada atual | Ponto que ainda impede o aceite final |
|---|---|---|---|
| **01 — Fundação, autenticação e segurança** | Autenticação, sessões, CSRF, RBAC, contas, rate limit e auditoria encadeada | CI de qualidade, MySQL 8.0, MariaDB 10.11, integração HTTP e Playwright | Implantação controlada, backup/schema do banco-alvo, revisão de contas/perfis, provisionamento e smoke tests locais |
| **02 — Gestão de alunos** | CRUD protegido, busca/filtros, situação ativo/inativo, detalhes e histórico, e-mail único | Migrations em MySQL/MariaDB, HTTP e Playwright em Chromium/Firefox/WebKit | Conferência visual/manual em ambiente local e dispositivo real |
| **03 — Planos, matrículas e revisão de vínculos legados** | Catálogo, ativação, contratação, snapshots, cancelamento, fila de revisão e retificação de legado | Migrations, domínio, persistência, concorrência e integração HTTP em MySQL/MariaDB | Teste visual/browser dos fluxos de planos/matrículas e smoke test local; confirmar os caminhos administrativos positivos de decisão/retificação de legado |

**Leitura correta do estado:** os três blocos têm evidência automatizada relevante. Isso não equivale a aceite funcional/operacional completo: ainda existem verificações manuais e lacunas específicas de navegador a executar e registrar.

## 2. Bloco 01 — Fundação, autenticação e segurança

### Escopo implementado

- Login/logout com sessão protegida, token CSRF, expiração e revogação persistente por versão da conta.
- Troca obrigatória da senha temporária e alteração voluntária de senha.
- Perfis Administrador, Gestor e Operador com RBAC validado no servidor.
- Administração de contas, mudança de perfil/status e revogação de sessões.
- Rate limit persistente para falhas de login.
- Auditoria append-only com encadeamento SHA-256, integridade, rollback e concorrência.
- Configuração de banco e provisionamento inicial de Administrador.

### Testes e evidências

| Camada | Arquivos / jobs |
|---|---|
| Qualidade e regras puras | `tests/database-configuration.php`, `tests/password-policy.php`, `tests/access-control.php` — job **PHP quality and unit tests** |
| Persistência e concorrência | `tests/database-audit-integrity.php`, `tests/database-login-rate-limit.php`, `tests/database-user-account-administration.php`, `tests/provision-user.sh` — job **Foundation database** em MySQL 8.0 e MariaDB 10.11 |
| Integração HTTP | `tests/foundation-http.sh`, `tests/foundation-account-http.sh` — job **Foundation HTTP integration (MySQL 8.0)** |
| Proteção do webroot | `tests/webroot-protection.sh` — job **Apache webroot protection** |
| Navegador | `tests/e2e-fitcontrol.mjs`: acesso anônimo/redirecionamento, primeiro login e troca de senha, logout/login e autenticação nos três navegadores |

### Pendências para aceite

- Confirmar backup íntegro do banco-alvo e inspecionar schema/engine antes de executar migrations em ambiente local ou de destino.
- Revisar contas preexistentes e confirmar os perfis administrativos legítimos após as migrations de RBAC.
- Confirmar/provisionar Administrador pelo procedimento de CLI.
- Executar e registrar smoke tests locais: login, troca de senha, sessão, RBAC, logout e auditoria.
- A validação automatizada de banco ocorre em bases descartáveis; não prova que o banco existente do XAMPP esteja pronto para receber migrations.

**Estado do bloco:** automação validada; aceite operacional ainda pendente.

## 3. Bloco 02 — Gestão de alunos

### Escopo implementado

- Cadastro, edição, listagem e pesquisa por nome, e-mail ou telefone.
- Filtros Ativos, Inativos e Todos; listagem padrão de ativos e totais independentes.
- Inativação/reativação por POST, com CSRF, RBAC, transação e auditoria.
- Detalhes e histórico de eventos do aluno.
- Exclusão física aposentada: endpoint legado retorna HTTP 410.
- E-mail único por aluno, também protegido por constraint no banco.

### Testes e evidências

| Camada | Arquivos / jobs |
|---|---|
| Migrations | `tests/migration-student-status.sh`, `tests/migration-student-status-constraint.sh`, `tests/migration-student-email-unique.sh` — job **Block 02 student status** em MySQL 8.0 e MariaDB 10.11 |
| HTTP / RBAC / auditoria | `tests/foundation-http.sh` — job **Foundation HTTP integration (MySQL 8.0)** |
| Navegador | `tests/e2e-fitcontrol.mjs`: Create/Read/Search/Update, estado vazio, inativar/reativar e filtro por status em Chromium, Firefox e WebKit |
| Responsividade e teclado | Mesmo E2E: viewport 390px e 320px, ausência de overflow global, região da tabela de funcionários focável e rolagem com setas, Home e End |

### Pendências para aceite

- Repetir os fluxos em ambiente local/XAMPP com banco previamente inspecionado e dados de teste controlados.
- Fazer inspeção visual/manual em navegador e, quando possível, dispositivo físico.
- Registrar evidências de cadastro, edição, busca, inativação, reativação, detalhes e histórico.

**Estado do bloco:** migrations, HTTP e E2E automatizados aprovados; aceite manual/local ainda pendente.

## 4. Bloco 03 — Planos, matrículas e revisão de vínculos legados

### Escopo implementado

- Catálogo de planos com rascunhos, ativação/inativação e controle de permissões.
- Criação e cancelamento transacional de matrículas.
- Cálculo temporal, intervalos, status e detecção de sobreposição.
- Snapshots dos dados contratuais no momento da matrícula.
- Revisão de vínculos legados sem inventar preços, vigências ou matrículas.
- Decisões e retificações de vigência com histórico append-only e auditoria.

### Testes e evidências

| Camada | Arquivos / jobs |
|---|---|
| Migrations e legado | `tests/migration-block-03.sh` — job **Block 03 migrations** em MySQL 8.0 e MariaDB 10.11 |
| Domínio puro | `tests/enrollment-period-calculator.php`, `tests/enrollment-interval.php`, `tests/enrollment-status.php` |
| Catálogo, matrícula e concorrência | `tests/database-plan-management.php`, `tests/database-plan-lock-concurrency.php`, `tests/database-enrollment-creation.php`, `tests/database-enrollment-cancellation.php`, `tests/database-enrollment-concurrency.php` |
| Revisão/retificação e concorrência | `tests/database-legacy-review-decision.php`, `tests/database-legacy-enrollment-rectification.php`, `tests/database-legacy-rectification-decision-concurrency.php`, `tests/database-legacy-review-rectification-concurrency.php` |
| HTTP / RBAC | Seção “Bloco 03 HTTP” de `tests/foundation-http.sh`, executada pelo job **Block 03 HTTP integration (MySQL 8.0)**. Cobre catálogo, criação/ativação de plano, formulário e criação de matrícula, snapshot, auditoria, cancelamento e restrições do Operador para administrar catálogo e revisar/retificar legado |

### Lacunas específicas identificadas

1. `tests/e2e-fitcontrol.mjs` não navega pelas telas de planos, matrículas, revisão ou retificação. Portanto, há E2E de navegador para os blocos 01/02, mas não para as telas do Bloco 03.
2. A integração HTTP positiva de catálogo, contratação e cancelamento está presente. **A inspeção direta de `tests/foundation-http.sh` confirmou que o fluxo HTTP positivo de decisão/retificação de legado não está coberto atualmente**: o Administrador abre a fila de revisão, e o Operador recebe negações 403, mas o script não envia uma decisão administrativa válida nem uma retificação válida. A lógica positiva está coberta em nível de serviço/persistência por `tests/database-legacy-review-decision.php` e `tests/database-legacy-enrollment-rectification.php`, incluindo estado da revisão, matrícula LEGADO, intervalos, eventos especializados e auditoria.
3. A inspeção visual e o smoke test dessas telas em ambiente local/XAMPP permanecem pendentes.

### Próxima validação recomendada do bloco

- Adicionar ou executar uma suíte E2E de navegador para: criar rascunho, ativar plano, contratar matrícula, verificar snapshot, cancelar matrícula, abrir fila de legado, registrar decisão e retificar vigência.
- Cobrir na suíte os perfis Administrador/Gestor/Operador e a negação de ações não autorizadas.
- Se a decisão/retificação administrativa não tiver teste HTTP positivo automatizado, adicioná-lo antes de declarar a cobertura completa.
- Reexecutar o conjunto em Chromium, Firefox e WebKit e publicar os artefatos em caso de falha.

**Estado do bloco:** migrations, domínio, persistência, concorrência e parte dos fluxos HTTP aprovados; cobertura de navegador e confirmação dos fluxos administrativos positivos de legado ainda pendentes.

## 5. Correções transversais de qualidade e segurança

Estas mudanças não são blocos funcionais adicionais, mas elevam a linha de base dos três blocos:

- **PR #15:** fixa referências de `shivammathur/setup-php` e habilita Dependabot.
- **PR #16:** remove `autofocus` e moderniza o teste de proteção do webroot.
- **PR #17:** atualiza `actions/checkout`.
- **PR #18:** adiciona Playwright E2E.
- **PR #20:** melhora navegação por teclado nas regiões de rolagem de tabelas.
- **PR #21:** adiciona detecção HTTPS por proxy explicitamente confiável e ajuste do cookie de sessão. Está Ready for review, aberta e sem merge. Os 14 checks foram aprovados no HEAD da branch; a alteração ainda não está na `main`.

A homologação do cookie `Secure`, do `REMOTE_ADDR` e de `TRUSTED_PROXY_IPS` requer ambiente HTTPS/proxy real e não pode ser substituída pelos testes simulados da CI.

## 6. O que não está contabilizado como bloco implementado

O README atual descreve **frequência, financeiro, grade, dashboard e relatórios** como escopo futuro, a ser integrado em PRs independentes. A PR #1 intitulada “transforma CRUD em dashboard FitControl para portfólio” permanece Draft e sem merge. Assim, esses módulos não entram nesta matriz como funcionalidades já integradas e validadas.

Planos e matrículas pertencem ao Bloco 03 desta etapa; o próprio README afirma isso. Não classificar os planos/matrículas como Bloco 05/Financeiro.

## 7. Snapshot da validação automatizada

No HEAD `b3e43362f31912d9bab29449d8c8270c0e36ee32`, branch da PR #21:

- **14/14 checks aprovados**.
- CI Foundation: [run #47696347958](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47696347958).
- Playwright: [run #47696347918](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47696347918).
- SonarCloud: Quality Gate Passed.
- O resultado de 14/14 é da branch da PR #21, que inclui a correção transversal ainda não mesclada; a `main` continua no SHA `142432a714485b0a42709794f6863dca3fa1f84b`.

## 8. Critério de encerramento do FitControl

O FitControl só pode ser declarado concluído após:
1. Fechar as pendências de cada bloco nesta matriz, sem usar a aprovação genérica da CI como substituta de evidência funcional.
2. Resolver a PR #21 por decisão explícita e confirmar CI/análise pós-merge, se integrada.
3. Executar E2E de navegador dos fluxos do Bloco 03 e confirmar os fluxos positivos de revisão/retificação legada.
4. Executar validação integrada em ambiente local controlado, após backup e inspeção do banco, sem aplicar migrations cegamente em banco existente.
5. Registrar smoke tests, pendências aceitas e aceite final.

Nenhuma entrega do Checkin Offline, Cidadão RAG ou outro repositório é pré-requisito para encerrar o FitControl.


### Esclarecimento após inspeção dos testes de legado (06/12/2026)

A inspeção direta dos scripts confirma a diferença entre camadas:
- **Positivo no domínio/banco:** decisão de revisão e retificação têm testes de serviço/persistência, incluindo idempotência, histórico e auditoria.
- **Positivo por HTTP:** não localizado em `tests/foundation-http.sh`; o script testa a abertura da fila para Administrador e as negações 403 para Operador, mas não executa os formulários/POSTs positivos de decisão e retificação para um perfil autorizado.
- **Concorrência:** os testes `tests/database-legacy-rectification-decision-concurrency.php` e `tests/database-legacy-review-rectification-concurrency.php` verificam disputas entre decisão e retificação no nível de serviço/banco.
- **Navegador:** `tests/e2e-fitcontrol.mjs` não navega pelos fluxos do Bloco 03.

**Lacuna confirmada:** adicionar teste HTTP positivo de decisão e retificação de legado e E2E de navegador dos fluxos do Bloco 03 antes do aceite integral do bloco.


## 23. Atualização de cobertura do Bloco 03 — PRs #22 e #23 (06/12/2026)

A inspeção e os testes mais recentes identificaram duas PRs complementares para fechar as lacunas de cobertura apontadas nas seções anteriores:

### PR #22 — integração HTTP positiva de revisão e retificação legada

- Estado atual: **Ready for review**, aberta, não mesclada.
- Branch: `test/block-03-legacy-review-http`.
- HEAD validado: `ee2f70936b0ea7115deafe03e90bae1e2cbe8a9c`.
- Arquivo alterado: `tests/foundation-http.sh`.
- Adiciona o fluxo administrativo positivo por HTTP: confirmação de vínculo legado, materialização da matrícula LEGADO, registro da decisão e da auditoria; envio da retificação de vigência, conversão de horário local para UTC, preservação dos intervalos anterior/novo, eventos especializados e auditoria.
- Repete a mesma retificação para verificar idempotência, sem duplicar evento especializado nem auditoria.
- Validação no HEAD: CI Foundation **12/12 jobs aprovados**, Playwright aprovado e SonarCloud Code Analysis aprovado — **14/14 checks** no total.

### PR #23 — E2E de navegador do Bloco 03

- Estado atual: **Ready for review**, aberta, não mesclada.
- Branch: `test/block-03-playwright-e2e`.
- HEAD validado: `0c03618e4dcad61d16feb791f2c01611e78c2424`.
- Arquivos alterados: `tests/e2e-fitcontrol.mjs` e `.github/workflows/playwright-e2e.yml`.
- O workflow prepara o banco descartável com as migrations e fixtures do Bloco 03.
- Chromium, Firefox e WebKit percorrem criação/ativação de plano, contratação e cancelamento de matrícula pela interface.
- Chromium percorre também a revisão positiva e a retificação de vigência de um vínculo legado; o teste confirma os períodos apresentados na tela.
- Mantém os cenários já existentes de autenticação, CRUD de alunos, responsividade e navegação por teclado.
- Validação no HEAD: CI Foundation **12/12 jobs aprovados**, Playwright aprovado em Chromium/Firefox/WebKit e SonarCloud Code Analysis aprovado — **14/14 checks** no total.

### Interpretação correta para a matriz

- As duas PRs cobrem camadas diferentes e não são redundantes: **#22 cobre a integração HTTP positiva e seus efeitos persistidos; #23 cobre os caminhos observáveis pela interface do navegador**.
- Os resultados verdes demonstram que as implementações de teste passam em suas respectivas branches.
- Como ambas continuam abertas e não mescladas, **a cobertura ainda não deve ser contabilizada como integrada na `main`**. A seção 4 e o resumo executivo permanecem conservadores até a integração.
- Após a integração autorizada, atualizar esta matriz para contabilizar cada camada na base integrada e registrar a validação pós-merge. Não é necessário repetir a inspeção manual do diff sem mudança de código; confirmar os checks exigidos na nova base.

### Estado atualizado das PRs

| PR | Escopo | Estado | Validação |
|---|---|---|---|
| #21 | Confiança explícita em proxy HTTPS e cookie de sessão | Ready for review; aberta, sem merge | 14/14 checks aprovados no HEAD da branch |
| #22 | Fluxos HTTP positivos de decisão e retificação legada | Ready for review; aberta, sem merge | 14/14 checks aprovados no HEAD da branch |
| #23 | E2E do Bloco 03 | Ready for review; aberta, sem merge | 14/14 checks aprovados no HEAD da branch |

**Base integrada permanece:** `main` em `142432a714485b0a42709794f6863dca3fa1f84b`. Nenhuma das PRs #21, #22 ou #23 foi mesclada nesta atualização.
