# Matriz de rastreabilidade e validação dos blocos — FitControl

**Data de atualização:** 2026-12-12  
**Repositório:** [Alex5762/academia-alunos-crud](https://github.com/Alex5762/academia-alunos-crud)  
**Base integrada atual (`main`):** `002f72bdaaecbba34bb3c3c75154b7713c1b43b6`  
**Último commit funcional de referência:** permanece anterior às PRs documentais #51–#54; consultar o histórico de PRs funcionais #42–#46.  
**Último commit integrado (PR #54, documental):** `002f72bdaaecbba34bb3c3c75154b7713c1b43b6`

> Esta matriz considera como implementado no FitControl aquilo que está integrado na `main`. As PRs #21, #22 e #23 foram integradas. Recursos descritos como escopo futuro ou mantidos em PRs não mescladas não são contabilizados como blocos concluídos.

## 1. Resumo executivo

**Estado atual pós-merge da PR #54 (2026-12-12):** a `main` está no commit `002f72bdaaecbba34bb3c3c75154b7713c1b43b6`. A PR #53 integrou a validação consolidada de release e o smoke test isolado de backup/restauração; a PR #54 atualizou README e matriz com as evidências e o plano de encerramento. Na validação pós-merge da base atual, a Foundation [run #49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499) concluiu com **14/14 jobs aprovados**, e o Playwright [run #49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488) passou em Chromium, Firefox e WebKit. O Bloco 05 tem primeira camada HTTP/interface integrada e testada; gateway/checkout e recursos financeiros avançados permanecem fora do escopo acordado. A homologação operacional em ambiente persistente continua pendente.

| Bloco | Escopo funcional encontrado no código integrado | Evidência automatizada atual | Ponto que ainda impede o aceite final |
|---|---|---|---|
| **01 — Fundação, autenticação e segurança** | Autenticação, sessões, CSRF, RBAC, contas, rate limit e auditoria encadeada | CI de qualidade, MySQL 8.0, MariaDB 10.11, integração HTTP e Playwright | Implantação controlada, backup/schema do banco-alvo, revisão de contas/perfis, provisionamento e smoke tests locais |
| **02 — Gestão de alunos** | CRUD protegido, busca/filtros, situação ativo/inativo, detalhes e histórico, e-mail único | Migrations em MySQL/MariaDB, HTTP e Playwright em Chromium/Firefox/WebKit | Conferência visual/manual em ambiente local e dispositivo real |
| **03 — Planos, matrículas e revisão de vínculos legados** | Catálogo, ativação, contratação, snapshots, cancelamento, fila de revisão e retificação de legado | Migrations, domínio, persistência, concorrência, HTTP positivo e Playwright em Chromium/Firefox/WebKit | Inspeção visual/manual e smoke test local/VM ainda pendentes |
| **04 — Frequência e check-in** | Check-in manual, elegibilidade de aluno/matrícula, histórico, filtros e indicadores | Migration 009, domínio, persistência, concorrência, HTTP e Playwright em Chromium/Firefox/WebKit; PR #31 integrada; CI pós-merge #2046 e Playwright #92 aprovados | Smoke test integrado no ambiente de destino e revisão operacional do banco antes de aplicar migration em banco persistente |
| **05 — Financeiro (primeira camada integrada; parcial)** | Migrations 010–013, domínio/persistência, tela `financeiro.php`, registro de pagamentos, cancelamento de cobrança sem pagamentos, histórico e resumo financeiro | `block-05-finance` em MySQL 8.0 e MariaDB 10.11; teste HTTP financeiro; Playwright executa pagamento/cancelamento e confere os resultados em Chromium, Firefox e WebKit; CI pós-merge #2089 (14/14) e Playwright #135 aprovados | Gateway/checkout, recorrência, parcelamento automático e estorno/devolução não implementados; homologação operacional em banco persistente pendente |

**Leitura correta do estado:** os cinco blocos têm evidência automatizada relevante na `main`, mas o Bloco 05 permanece parcial. Isso não equivale a aceite funcional/operacional completo: permanecem verificações manuais, inspeção visual e homologação operacional.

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
| Navegador | `tests/e2e-fitcontrol.mjs`: acesso anônimo/redirecionamento, primeiro login e troca de senha, logout/login e autenticação nos três navegadores; testes de Bloco 03 adicionados pela PR #23 |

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
| HTTP / RBAC | Seção “Bloco 03 HTTP” de `tests/foundation-http.sh`, executada pelo job **Block 03 HTTP integration (MySQL 8.0)**. Cobre catálogo, criação/ativação de plano, contratação, snapshot, cancelamento, decisão positiva e retificação positiva de vínculo legado, conversão UTC, auditoria, idempotência e restrições do Operador |

### Lacunas específicas identificadas

1. A cobertura automatizada do Bloco 03 foi complementada e integrada pelas PRs #22 e #23: HTTP positivo de decisão/retificação legada e E2E de interface para planos, matrículas, cancelamento e revisão/retificação legada.
2. A inspeção visual e o smoke test dos fluxos em ambiente local/XAMPP permanecem pendentes; a CI usa bancos descartáveis e navegadores automatizados, não substitui a homologação no ambiente de destino.

### Próxima validação recomendada do bloco

- Executar smoke test visual/local para criar/ativar plano, contratar matrícula, verificar snapshot, cancelar matrícula, abrir fila de legado, registrar decisão e retificar vigência.
- Registrar as evidências do ambiente XAMPP após backup e inspeção do schema existente.
- Manter os testes automatizados em CI como regressão contínua; não reaplicar migrations da suíte sobre banco persistente.

**Estado do bloco:** migrations, domínio, persistência, concorrência, HTTP positivo e E2E aprovados na linha integrada; aceite manual/local ainda pendente.

## 5. Correções transversais de qualidade e segurança

Estas mudanças não são blocos funcionais adicionais, mas elevam a linha de base dos três blocos:

- **PR #15:** fixa referências de `shivammathur/setup-php` e habilita Dependabot.
- **PR #16:** remove `autofocus` e moderniza o teste de proteção do webroot.
- **PR #17:** atualiza `actions/checkout`.
- **PR #18:** adiciona Playwright E2E.
- **PR #20:** melhora navegação por teclado nas regiões de rolagem de tabelas.
- **PR #21:** adiciona detecção HTTPS por proxy explicitamente confiável e ajuste do cookie de sessão. **Integrada** na `main` pelo commit `b8c7f98740f7be8569704fb730e305670d8ac5cd`.

A homologação do cookie `Secure`, do `REMOTE_ADDR` e de `TRUSTED_PROXY_IPS` requer ambiente HTTPS/proxy real e não pode ser substituída pelos testes simulados da CI.

## 6. Escopo integrado parcialmente e módulos ainda não contabilizados como concluídos

**Bloco 05 — Financeiro (primeira camada integrada; parcial):** a `main` contém migrations 010–013, domínio/persistência, tela `financeiro.php`, endpoints HTTP autenticados e protegidos por RBAC/CSRF para registrar pagamentos e cancelar cobranças elegíveis sem pagamentos, além de histórico e resumo financeiro. A PR #42 integrou a interface/endpoints e a PR #44 ampliou o Playwright para executar os fluxos de pagamento/cancelamento e conferir os resultados nos três navegadores. A CI Foundation atual executa os testes financeiros e o smoke test de backup/restore em schemas descartáveis MySQL 8.0 e MariaDB 10.11.

Isso **não** equivale a um módulo financeiro completo: gateway/checkout, cobrança recorrente, parcelamento automático e estorno/devolução permanecem fora do escopo integrado acordado. Não classificar essas funcionalidades como entregues. A homologação operacional em banco persistente também permanece pendente.

**Frequência e check-in:** o Bloco 04 está integrado à `main` pela PR #31 e tem cobertura HTTP/E2E automatizada. Grade fixa de aulas e módulos completos adicionais de dashboard/relatórios permanecem fora da linha integrada atual, sujeitos a escopo e revisão próprios.

Planos e matrículas pertencem ao Bloco 03, não ao Bloco 05.

**Nota histórica:** versões anteriores desta seção diziam que a raiz da `main` não continha `financeiro.php` nem endpoints HTTP. Essa afirmação correspondia ao estado anterior à PR #42 e não descreve a base atual; foi substituída por esta descrição para evitar conflito com o README e com o código integrado.

## 7. Snapshot histórico da validação automatizada antes do merge da PR #21

Esta seção preserva a evidência coletada na branch da PR #21 antes de sua integração. Ela não descreve o estado atual da `main`; a consolidação atual e a validação pós-merge estão registradas na seção 24.

No HEAD `b3e43362f31912d9bab29449d8c8270c0e36ee32`, branch da PR #21:

- **14/14 checks aprovados**.
- CI Foundation: [run #47696347958](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47696347958).
- Playwright: [run #47696347918](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47696347918).
- SonarCloud: Quality Gate Passed.
- **Contexto histórico:** neste snapshot, a PR #21 ainda não estava mesclada e a `main` estava no SHA `142432a714485b0a42709794f6863dca3fa1f84b`. A PR #21 foi integrada depois; consulte a seção 24 para o estado atual.

## 8. Critério de encerramento do FitControl

O FitControl só pode ser declarado concluído após:
1. Revisar as evidências automatizadas integradas dos Blocos 01, 02 e 03 e registrar qualquer regressão ou pendência residual.
2. Executar validação integrada em ambiente local controlado, após backup e inspeção do banco, sem aplicar migrations cegamente em banco existente.
3. Confirmar os IPs reais dos proxies, `TRUSTED_PROXY_IPS`, `REMOTE_ADDR` e o atributo `Secure` do cookie em HTTPS real.
4. Registrar smoke tests, pendências aceitas e aceite final.

Nenhuma entrega do Checkin Offline, Cidadão RAG ou outro repositório é pré-requisito para encerrar o FitControl.


### Esclarecimento após inspeção dos testes de legado (06/12/2026)

A inspeção direta dos scripts confirma a diferença entre camadas:
- **Positivo no domínio/banco:** decisão de revisão e retificação têm testes de serviço/persistência, incluindo idempotência, histórico e auditoria.
- **Positivo por HTTP:** não localizado em `tests/foundation-http.sh`; o script testa a abertura da fila para Administrador e as negações 403 para Operador, mas não executa os formulários/POSTs positivos de decisão e retificação para um perfil autorizado.
- **Concorrência:** os testes `tests/database-legacy-rectification-decision-concurrency.php` e `tests/database-legacy-review-rectification-concurrency.php` verificam disputas entre decisão e retificação no nível de serviço/banco.
- **Navegador:** `tests/e2e-fitcontrol.mjs` não navega pelos fluxos do Bloco 03.

**Lacuna confirmada:** adicionar teste HTTP positivo de decisão e retificação de legado e E2E de navegador dos fluxos do Bloco 03 antes do aceite integral do bloco.


## 23. Registro histórico de cobertura do Bloco 03 — PRs #22 e #23 (06/12/2026)

Esta seção registra o estado das PRs antes de seus merges. Os estados e SHAs abaixo são históricos; após as integrações, a situação vigente está consolidada na seção 24.

A inspeção e os testes identificaram duas PRs complementares para fechar as lacunas de cobertura apontadas nas seções anteriores:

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

**Registro histórico:** esta seção descrevia o estado anterior à integração das PRs #21, #22 e #23. Consulte a seção 24 para o estado integrado mais recente, na `main` `cc33a9abdeb52ca36ca23fc417495a6f155f027d`.
## 24. Consolidação após integração das PRs #21, #22 e #23 — 06/12/2026

Esta seção prevalece sobre os snapshots históricos anteriores quando houver divergência de status.

### Estado da linha integrada

- `main`: `cc33a9abdeb52ca36ca23fc417495a6f155f027d`.
- PR #21 — segurança HTTPS/proxy confiável: integrada no commit `b8c7f98740f7be8569704fb730e305670d8ac5cd`.
- PR #22 — fluxos HTTP positivos de decisão e retificação legada: integrada no commit `343e9ef8966671205cf3c898b8f310d0d2483d0f`.
- PR #23 — E2E de navegador do Bloco 03: integrada no commit `cc33a9abdeb52ca36ca23fc417495a6f155f027d`.

### Evidência de integração das coberturas do Bloco 03

**HTTP positivo — PR #22**
- `tests/foundation-http.sh` executa o bloco quando `FITCONTROL_BLOCK_03=1`.
- O job **Block 03 HTTP integration (MySQL 8.0)** confirmou no log: “Bloco 03 HTTP: catálogo, contratação, cancelamento, decisão/retificação legada positiva e RBAC Operador: OK”.
- A cobertura verifica a decisão de vínculo, matrícula LEGADO materializada, auditoria, retificação de vigência, conversão local para UTC, evento especializado com intervalo anterior/novo e idempotência.

**Navegador — PR #23**
- `tests/e2e-fitcontrol.mjs` executa criação/ativação de plano, matrícula e cancelamento em Chromium, Firefox e WebKit.
- Chromium executa também a revisão positiva e a retificação de vigência de vínculo legado.
- O log confirmou: “Playwright E2E aprovado em Chromium, Firefox e WebKit; Bloco 03 inclui catálogo, matrícula e cancelamento nos três engines e revisão/retificação legada no Chromium”.

### Estado de validação

- Antes do merge, as branches sincronizadas das PRs #22 e #23 tiveram **14/14 checks aprovados** cada uma (12 jobs de CI Foundation, Playwright e SonarCloud).
- Após o merge da PR #23 na `main` `cc33a9abdeb52ca36ca23fc417495a6f155f027d`, a validação pós-merge terminou com **14/14 checks aprovados**: 12/12 jobs da CI Foundation, Playwright E2E e SonarCloud Code Analysis.
- CI pós-merge: [run #47706671295](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47706671295).
- Playwright pós-merge: [run #47706671294](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47706671294); job Browser E2E (Chromium, Firefox, WebKit) concluído com sucesso.
- O resultado dos testes automatizados não substitui inspeção visual, smoke tests locais ou homologação de HTTPS/proxy real.

### Pendências para o aceite final

1. Executar smoke tests integrados em ambiente local/XAMPP, depois de backup e inspeção do schema existente.
2. Em ambiente HTTPS real, confirmar `REMOTE_ADDR`, a lista exata `TRUSTED_PROXY_IPS`, a sobrescrita de `X-Forwarded-Proto` pelo proxy e o atributo `Secure` no cookie.
3. Registrar as evidências manuais e o aceite final do FitControl.

**Situação:** as três PRs de estabilização/cobertura (#21, #22 e #23) estão integradas. O Bloco 03 agora tem testes automatizados positivos por HTTP e E2E; o projeto ainda não deve ser declarado operacionalmente homologado até fechar as verificações locais e de infraestrutura.

## 25. Homologação de referência na VM Muse — 06/12/2026

Esta seção atualiza o destino de homologação: a VM Muse é o ambiente de referência desta etapa; instalar XAMPP no notebook não é requisito. As seções anteriores permanecem como histórico da evolução e das pendências identificadas.

### Ambiente e evidência confirmados

- Repositório avaliado no HEAD `42e9e94145be30ca17798bc0a92c461a10e9e6ce`.
- Ubuntu 24.04.5 LTS, PHP 8.2.36, MariaDB 10.11.14 e Apache 2.4.58.
- Instalação limpa em banco descartável `academia_alunos`: schema base, migrations 001–008 e 015, marcador histórico e inicialização/verificação da cadeia de auditoria.
- Diagnóstico estrutural: 12 tabelas InnoDB, 10 FKs, 1 CHECK, 8 triggers; dois alunos fictícios, duas revisões `PENDENTE_REVISAO`, sem matrículas inventadas.
- CI pós-merge da PR #25: 12/12 jobs Foundation e Playwright E2E aprovado; total **13/13 jobs**. [CI Foundation](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47713649496) · [Playwright E2E](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47713649530).
- Relatório detalhado: [`docs/relatorio-homologacao-vm-muse-2026-12-06.md`](relatorio-homologacao-vm-muse-2026-12-06.md).
- Runbook de retomada: [`docs/runbook-homologacao-vm-muse.md`](runbook-homologacao-vm-muse.md).

### Limites preservados

- A VM descartável não representa o banco pessoal do notebook Windows e não comprova compatibilidade com MariaDB 10.4.32.
- Migration 016 e diagnóstico de duplicidades de e-mail permanecem fora do escopo deste ciclo.
- Smoke tests manuais dos Blocos 01/02 não foram executados neste ciclo.
- Nenhum script da pasta `tests/` foi executado durante o diagnóstico da VM.
- HTTPS/proxy real permanece sem homologação.
- A declaração explícita `ENGINE=InnoDB` foi integrada em `banco.sql` pela PR #27. O teste `tests/migration-block-03.sh` verifica a engine imediatamente após importar o schema base, antes das migrations dependentes de FKs. Isso garante novas criações; `CREATE TABLE IF NOT EXISTS` não converte tabelas existentes.

**Estado:** instalação limpa e inspeção estrutural na VM Muse aprovadas; homologação de referência registrada. As pendências acima não devem ser descritas como concluídas.


## 26. Declaração explícita de InnoDB integrada — 07/12/2026

- PR [#27](https://github.com/Alex5762/academia-alunos-crud/pull/27) integrada na `main`.
- Merge commit: `3438d21f4aeb628b70a79bb411ae1aa50c110e28`.
- Arquivos: `banco.sql` e `tests/migration-block-03.sh`.
- O schema base declara `ENGINE=InnoDB` na criação de `alunos`.
- O teste de migração verifica `information_schema.TABLES.ENGINE = InnoDB` imediatamente após importar `banco.sql`, antes das migrations 001–004.
- A suíte existente cobre MySQL 8.0 e MariaDB 10.11, sem job redundante.
- Validação da PR #27: **14/14 checks aprovados**, incluindo CI Foundation, Playwright E2E e SonarCloud.
- A validação pós-merge foi concluída com os mesmos 14/14 checks aprovados.
- Limite: `CREATE TABLE IF NOT EXISTS` não altera a engine de tabelas já existentes; a mudança vale para novas criações do schema base. Nenhuma conversão de banco persistente foi executada.

**Estado:** melhoria de robustez do schema base integrada e validada automaticamente. A homologação manual/infraestrutura descrita nas seções anteriores continua pendente e não é substituída por esta CI.


## 27. Reconciliação documental e estado integrado — 07/12/2026

- PR [#28](https://github.com/Alex5762/academia-alunos-crud/pull/28) e PR [#29](https://github.com/Alex5762/academia-alunos-crud/pull/29) integradas à `main`.
- Commit atual da `main`: `84bb12bf5db507b40797841b106605c5ed9b9dc7` (squash merge da PR #29; pai `6630add7f8526faea4d4ac4a2dee8646a1e07853`).
- A PR #29 reconciliou o README e o checkpoint do Bloco 03 com o merge da PR #12 e documentou a cobertura automatizada da migration 016 em bancos descartáveis.
- CI pós-merge da PR #29: **14/14 checks aprovados**, incluindo SonarCloud, qualidade/testes PHP, proteção Apache, integração HTTP, migrations e persistência em MySQL 8.0/MariaDB 10.11 e Playwright em Chromium/Firefox/WebKit.
- As PRs antigas #8 e #13 foram fechadas sem merge por conterem documentação histórica superada ou redundante. A PR #1 permanece Draft como referência histórica; não foi integrada.

### Pendências operacionais preservadas

- A CI da migration 016 em bancos descartáveis não equivale à aplicação ou homologação dessa migration em banco persistente da VM ou do notebook.
- A instalação limpa/inspeção da VM Muse documentada na seção 25 continua limitada às migrations 001–008 e 015; a migration 016 não foi aplicada naquele ciclo.
- Permanecem pendentes os smoke tests manuais dos Blocos 01/02, a homologação HTTPS/proxy real e qualquer eventual preflight/aplicação controlada da migration 016 em banco existente.
- A VM descartável não comprova compatibilidade com MariaDB 10.4.32 nem representa o banco pessoal Windows/XAMPP.
- Não converter tabelas existentes automaticamente: `CREATE TABLE IF NOT EXISTS` e a declaração `ENGINE=InnoDB` no schema base não alteram a engine de tabelas já criadas.

**Estado:** código e documentação citados estão integrados e a CI pós-merge está aprovada. O aceite operacional completo continua pendente das verificações de ambiente real, backup, inspeção, preflight e smoke tests descritos nesta matriz.


## 28. Bloco 04 — Frequência e check-in integrado — 07/12/2026

- PR [#31](https://github.com/Alex5762/academia-alunos-crud/pull/31) integrada por squash.
- Commit integrado: `811fae052bd7b5685db43ecc659f5d2e051ea9fa`.
- Escopo: migration 009, serviço transacional de check-in, endpoint POST com autenticação/RBAC/CSRF, indicadores, histórico e filtros.
- CI pré-merge da branch: Attendance #39/#40 (3/3 jobs cada), Foundation #2044 (12/12) e Playwright #90 aprovado nos três engines.
- Correção visual do botão “Aplicar filtros” validada nas capturas Playwright #90.
- Pós-merge: Foundation #2046 concluída com 12/12 jobs aprovados; Playwright E2E #92 concluído com sucesso em Chromium, Firefox e WebKit.
- Evidências pós-merge: [Foundation #2046](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47918026770) · [Playwright #92](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47918026465).
- Homologação manual na VM Muse em banco descartável: 20 itens aprovados, 0 reprovados e 6 pendentes na rodada HTTP inicial; 80 requisições, 0 respostas 500, 7/7 links internos HTTP 200 e cadeia de auditoria íntegra. O teste HTTP de GESTOR foi posteriormente aprovado no CI.
- Limites: os testes negativos de `attendance.view`/`attendance.register` não são alcançáveis com a matriz RBAC atual, pois os três perfis têm ambas permissões; isso não foi alterado. A homologação da VM não comprova o estado do banco pessoal nem a compatibilidade com MariaDB 10.4.32.
- O aceite automatizado do Bloco 04 está concluído; não equivale à homologação operacional do sistema inteiro.


## 29. Bloco 05 — reforço do cleanup financeiro e validação pós-merge — 08/12/2026

- PR [#35](https://github.com/Alex5762/academia-alunos-crud/pull/35) integrada por squash; commit: `c3c4896017424ff9216f90755271dedf70e9806f`.
- Escopo restrito a `tests/database-finance.php`: o cleanup confirma a remoção das fixtures de pagamentos, cobranças, matrículas, alunos e planos, preserva o usuário ator referenciado pela auditoria, preserva os eventos append-only e revalida a cadeia SHA-256.
- CI pré-merge: Foundation #2060 com 14/14 jobs aprovados; Playwright #106 aprovado; SonarCloud Quality Gate aprovado, sem novos problemas ou riscos reportados.
- Validação pós-merge: Foundation #2061 com 14/14 jobs aprovados; Playwright #107 aprovado em Chromium, Firefox e WebKit.
- Evidências pós-merge: [Foundation #2061](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48213032612) · [Playwright #107](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48213032673).
- A branch `main` permanece protegida, com os cinco checks obrigatórios configurados. Nenhuma migration ou banco persistente foi alterado pela PR #35.
- A evidência desta seção confirma a automação de testes financeiros e a integridade do cleanup no banco descartável do CI; não representa homologação operacional completa do Bloco 05 em banco persistente.

**Estado:** reforço de cleanup financeiro integrado e validado em CI pós-merge. A documentação não atribui nomes ou significados a T1–T4 porque não foi encontrada definição rastreável desses rótulos na matriz atual; eles não devem ser inventados. O aceite operacional do sistema continua condicionado às pendências de ambiente real, backup, inspeção, preflight e smoke tests registradas nesta matriz.


## 30. Reconciliação do escopo financeiro integrado — 09/12/2026

- A inspeção da `main` `681dc20dd7192a4018da3f464324764aab95d2da` confirmou as migrations `010_financeiro.sql`, `011_pagamento_idempotencia.sql`, `012_pagamentos_append_only.sql` e `013_financeiro_valores_positivos.sql`.
- O domínio integrado inclui `FinanceService`, `FinancePaymentHistoryQuery`, `FinanceDashboardStatus`, `FinanceMoneyFormatter` e `FinanceReportQuery`. Os testes `tests/database-finance.php`, `tests/finance-dashboard-status.php`, `tests/finance-money-format.php` e `tests/report-period.php` validam regras e persistência; o job `block-05-finance` prepara schema descartável e roda em MySQL 8.0/MariaDB 10.11.
- A suíte cobre criação de cobrança na contratação, pagamentos parciais, idempotência, concorrência, datas retroativas/futuras, cancelamento de cobrança sem pagamentos, imutabilidade de pagamentos, relatórios FN-01 a FN-06 e integridade de auditoria.
- A raiz da `main` não contém tela `financeiro.php` nem endpoints HTTP financeiros integrados. A CI HTTP atual aplica as migrations financeiras para preparar o cenário, mas seus fluxos HTTP positivos são do Bloco 03; não deve ser apresentada como cobertura HTTP do financeiro.
- Gateway/checkout, cobrança recorrente, parcelamento automático e estorno/devolução permanecem fora do escopo integrado. A PR #1 permanece Draft e não deve ser usada como evidência de integração.
- Validação pós-merge da PR #36: Foundation #2063 com 14 jobs aprovados, Playwright #109 aprovado nos três engines e SonarCloud aprovado; total de 16 checks concluídos com sucesso. [Foundation #2063](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48221064197) · [Playwright #109](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48221064238).

**Estado:** fundação financeira de domínio/persistência integrada e automatizada; fluxo HTTP, interface e integração de pagamento externo não concluídos. A homologação operacional do módulo em banco persistente continua pendente.


## 31. Pós-merge da PR #37 — reconciliação documental — 09/12/2026

- PR [#37](https://github.com/Alex5762/academia-alunos-crud/pull/37) integrada por squash no commit `17c1ddeb5e5c4e0960874c4109a92c0f28df92ac`.
- Escopo restrito a `README.md` e a esta matriz de rastreabilidade; nenhuma migration, serviço, endpoint, tela, workflow ou banco foi alterado.
- Antes do merge, a CI Foundation #2064 concluiu com 14/14 jobs aprovados, Playwright #110 passou em Chromium, Firefox e WebKit e o SonarCloud aprovou o Quality Gate.
- A PR #37 esclarece que o Bloco 05 tem fundação de domínio/persistência integrada, mas não possui fluxo HTTP/tela financeira integrado; gateway/checkout, recorrência, parcelamento automático e estorno/devolução permanecem fora do escopo entregue.
- Esta integração foi documental. Não houve homologação operacional nova nem alteração de banco persistente; as pendências dos Blocos 01–05 continuam conforme esta matriz.

**Estado:** reconciliação documental integrada. Os checks citados são validações da PR antes do merge; não são apresentados como uma nova execução pós-merge.

## 32. Pós-merge da PR #38 — reconciliação documental e CI — 09/12/2026

- PR [#38](https://github.com/Alex5762/academia-alunos-crud/pull/38) integrada por squash no commit `cbf9e6f3064e1edd3150d6f0ec472ce633baceb8`.
- Escopo restrito a `README.md` e a esta matriz; nenhuma alteração em código de aplicação, migrations, workflows ou banco.
- Validação pós-merge no commit integrado: CI Foundation com **14/14 jobs aprovados**, Playwright E2E aprovado em Chromium, Firefox e WebKit e SonarCloud Code Analysis aprovado; **16/16 checks concluídos com sucesso**.
- Evidências: [CI Foundation #48223828704](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48223828704) · [Playwright #48223828661](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48223828661) · [SonarCloud check](https://github.com/Alex5762/academia-alunos-crud/commit/cbf9e6f3064e1edd3150d6f0ec472ce633baceb8/checks).
- A validação confirma a integridade automatizada da linha integrada; não representa homologação manual/local nem aceite operacional dos blocos.

**Estado:** PR #38 integrada e validada em CI pós-merge; pendências operacionais e funcionais dos Blocos 01–05 permanecem conforme esta matriz.


## 33. Pós-merge da PR #39 — atualização documental e CI — 09/12/2026

- PR [#39](https://github.com/Alex5762/academia-alunos-crud/pull/39) integrada por squash no commit `8ecda294c33ee6c00ef52fcc039cb5594103c76e`.
- Escopo restrito a esta matriz de rastreabilidade; nenhuma alteração em código de aplicação, migrations, workflows ou banco.
- A PR corrigiu a referência do commit integrado após a PR #38, removeu duplicação textual no resumo executivo e registrou a validação pós-merge da PR #38.
- Validação pós-merge da PR #39: CI Foundation com **14/14 jobs aprovados**, Playwright E2E aprovado em Chromium, Firefox e WebKit e SonarCloud Code Analysis aprovado; **16/16 checks concluídos com sucesso**.
- Evidências: [CI Foundation #48225384893](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48225384893) · [Playwright #48225384862](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48225384862) · [checks do commit](https://github.com/Alex5762/academia-alunos-crud/commit/8ecda294c33ee6c00ef52fcc039cb5594103c76e/checks).
- A execução confirma a integridade automatizada da linha integrada. Não representa nova homologação manual/local, inspeção visual ou aceite operacional dos blocos.

**Estado:** PR #39 integrada e validada em CI pós-merge; pendências operacionais e funcionais dos Blocos 01–05 permanecem conforme esta matriz.


## 34. Pós-merge da PR #40 — atualização documental e validação completa — 09/12/2026

- PR [#40](https://github.com/Alex5762/academia-alunos-crud/pull/40) integrada por squash no commit `c2d2caae604e48f206f41fb3645006c7e1e8cb95`.
- Escopo da PR #40 restrito à atualização desta matriz após a integração da PR #39; nenhuma alteração em código de aplicação, migrations, workflows ou banco.
- Validação pós-merge no commit integrado: CI Foundation com **14/14 jobs aprovados**, Playwright E2E aprovado em Chromium, Firefox e WebKit e SonarCloud Code Analysis aprovado; **16/16 checks concluídos com sucesso**.
- Evidências: [CI Foundation #48227131174](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48227131174) · [Playwright #48227131333](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48227131333) · [checks do commit](https://github.com/Alex5762/academia-alunos-crud/commit/c2d2caae604e48f206f41fb3645006c7e1e8cb95/checks).
- A validação confirma a integridade automatizada da linha integrada. Não representa homologação manual/local, inspeção visual em dispositivo físico, homologação HTTPS/proxy real ou aceite operacional dos blocos.
- As pendências funcionais e operacionais descritas nesta matriz permanecem: o Bloco 05 continua parcial, e o aceite operacional depende das verificações de ambiente real, backup, inspeção, preflight e smoke tests aplicáveis.

**Estado:** PR #40 integrada e validada em CI pós-merge com 16/16 checks aprovados; não houve alteração de código nem homologação operacional nova.


## 35. Pós-merge da PR #42 — primeira camada HTTP e interface financeira — 09/12/2026

- PR [#42](https://github.com/Alex5762/academia-alunos-crud/pull/42) integrada por squash no commit `ecd332f5db543ba0f6a3a4bcf2ceaa0e00061a04`.
- Escopo: `financeiro.php`, `registrar-pagamento.php`, `cancelar-cobranca.php`, `finance.css`, navegação do painel, teste HTTP `tests/finance-http.sh` e cobertura E2E da estrutura/responsividade da tela.
- A tela apresenta resumo de recebimentos, saldos cobráveis/em revisão, filtro por período, cobranças e histórico de pagamentos. O endpoint de pagamento reaproveita `FinanceService::registerPayment()` e idempotência transacional; o cancelamento reaproveita `cancelUnpaidCharge()` e só permite cobrança sem pagamentos, após cancelamento da matrícula.
- Os fluxos aplicam autenticação, RBAC e CSRF. Pagamentos continuam append-only. Não foram adicionadas migrations nem alterações em banco persistente.
- CI pré-merge: Foundation #48238124313 com 14 jobs aprovados, Playwright #48238124271 aprovado em Chromium/Firefox/WebKit e SonarCloud Quality Gate aprovado (16 checks).
- Validação pós-merge: CI Foundation [#48239647056](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48239647056) concluída com **14/14 jobs aprovados**, incluindo `Block 05 finance` em MySQL 8.0/MariaDB 10.11 e integração HTTP financeira.
- Na entrega original da PR #42, o Playwright verificava estrutura, formulários e responsividade; a submissão dos endpoints era coberta pelo teste HTTP. A PR #44 ampliou essa cobertura para executar os formulários no navegador, conforme registrado na seção 36.
- Limites: checkout Stripe/Mercado Pago, recorrência, parcelamento automático, estorno/devolução e homologação operacional em banco persistente continuam pendentes/fora do escopo desta entrega. O Bloco 05 permanece parcial.

**Estado:** primeira camada utilizável do Bloco 05 integrada e validada na CI pós-merge. Não representa aceite operacional completo nem conclusão do módulo financeiro.


## 36. Pós-merge da PR #44 — execução financeira pelo navegador — 09/12/2026

- PR [#44](https://github.com/Alex5762/academia-alunos-crud/pull/44) integrada por squash no commit `3b5c269556655be93586c0867c5c1c201f82b4aa`.
- Escopo restrito a `tests/e2e-fitcontrol.mjs`; nenhuma migration, regra de domínio, endpoint ou banco persistente foi alterado.
- O cenário E2E registra um pagamento parcial de R$ 1,00 pela interface, seleciona PIX, confirma a mensagem de sucesso, recarrega a tela e verifica o histórico com método e observação.
- O cenário também cancela pela interface uma cobrança elegível sem pagamentos, confirma o sucesso, recarrega a tela e verifica que a ação de cancelamento não permanece disponível.
- Os fluxos são executados em Chromium, Firefox e WebKit, no banco descartável preparado pelo workflow Playwright.
- Validação pós-merge no commit integrado: CI Foundation [#48242725883](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48242725883) concluída com **14/14 jobs aprovados**; Playwright E2E [#48242725927](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48242725927) concluído com sucesso nos três engines.
- O resultado amplia a validação automatizada do fluxo financeiro pela interface. Não representa gateway/checkout, recorrência, parcelamento automático, estorno/devolução nem homologação operacional em banco persistente.

**Estado:** PR #44 integrada e validada em CI pós-merge. O Bloco 05 permanece parcial e a homologação operacional do FitControl continua pendente.


## 37. Checklist de encerramento da versão atual — pendente de execução

Este checklist separa evidência automatizada de aceite operacional. Marcar cada item somente após executar e registrar a evidência no ambiente de destino. A VM Muse é volátil; antes de cada sessão, seguir seu preflight e não presumir que arquivos, serviços ou banco persistem. XAMPP no notebook do desenvolvedor não é requisito.

- [ ] **Definir o ambiente-alvo e responsável:** identificar explicitamente host, versão de PHP, servidor web, banco/versão e janela autorizada. Não usar banco pessoal nem banco desconhecido como alvo de teste.
- [ ] **Backup e recuperação:** confirmar backup completo, localização segura, data, tamanho e procedimento de restauração testado ou evidenciado antes de qualquer alteração.
- [ ] **Identidade e estrutura do banco:** confirmar schema correto, engine InnoDB nas tabelas relacionadas, tabelas/colunas/índices/triggers existentes e compatibilidade com a versão de banco. Interromper se houver divergência não explicada.
- [ ] **Estado das migrations:** inventariar migrations já aplicadas e pendentes, incluindo a sequência financeira 010–013 e a migration 016 quando aplicável. Não reaplicar migration nem executar scripts de preparação de testes sobre banco persistente.
- [ ] **Contas e perfis:** revisar contas preexistentes, confirmar que somente pessoas autorizadas possuem perfil Administrador, provisionar/revisar o primeiro administrador conforme o runbook e validar troca de senha temporária.
- [ ] **Smoke tests funcionais:** registrar login/logout, sessão, troca de senha, permissões por perfil, CRUD e busca de alunos, planos/matrículas, revisão legada, check-in/frequência e fluxos financeiros disponíveis no escopo implantado.
- [ ] **Financeiro:** validar visualização de cobranças/histórico, registro de pagamento parcial, idempotência percebida pelo fluxo aplicável e cancelamento somente de cobrança elegível sem pagamentos. Não interpretar gateway/checkout, recorrência, parcelamento automático ou estorno/devolução como entregues.
- [ ] **Inspeção visual e responsividade:** conferir navegação, formulários, mensagens, tabelas e telas em viewport desktop e móvel no ambiente de destino; registrar eventuais diferenças dos testes Playwright.
- [ ] **HTTPS e proxy:** confirmar HTTPS externo, IPs efetivamente vistos em `REMOTE_ADDR`, lista exata `TRUSTED_PROXY_IPS`, sobrescrita de `X-Forwarded-Proto` pelo proxy confiável e atributo `Secure` do cookie em acesso HTTPS. Não considerar CI substituta dessa verificação real.
- [ ] **Auditoria e integridade:** confirmar que operações críticas geram eventos esperados e que a cadeia de auditoria permanece íntegra, sem inserção/alteração manual de eventos.
- [ ] **Registro de resultados:** documentar data, ambiente, versão/commit implantado, responsável, passos executados, resultados, evidências e itens bloqueados. Não marcar itens não executados como aprovados.
- [ ] **Aceite e release:** após corrigir bloqueios e revisar limitações conhecidas, registrar aceite explícito do responsável e só então preparar uma release estável.

**Critério de encerramento:** a versão atual pode ser considerada operacionalmente aceita somente após os itens aplicáveis serem executados no ambiente-alvo, os bloqueios serem resolvidos ou formalmente aceitos e as evidências serem registradas. A aprovação de CI/Playwright comprova os cenários automatizados nos ambientes descartáveis, não substitui backup, inspeção do banco real, configuração de infraestrutura ou aceite operacional.

## 38. Pós-merge da PR #45 — reconciliação documental e CI — 09/12/2026

- PR [#45](https://github.com/Alex5762/academia-alunos-crud/pull/45) integrada por squash no commit `c84fada6873b37c4922499fe0a8ea4c7e98044e3`.
- Escopo restrito a `README.md` e a esta matriz de rastreabilidade: atualização do estado da PR #44, correção da descrição histórica da cobertura Playwright e checklist de encerramento operacional.
- Nenhum arquivo de aplicação, migration, regra de domínio ou banco foi alterado pela PR #45.
- Validação pós-merge: CI Foundation [#48248632950](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48248632950) concluída com **14/14 jobs aprovados**; Playwright E2E [#48248632986](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48248632986) concluído com sucesso em Chromium, Firefox e WebKit.
- SonarCloud da PR #45 aprovou o Quality Gate antes do merge. Não houve nova alteração de código que justificasse tratar essa análise como homologação operacional.
- A PR #45 não executou homologação na VM Muse nem em banco persistente. O checklist da seção 37 permanece pendente de execução no ambiente-alvo.

**Estado:** PR #45 integrada e validada na CI pós-merge. A homologação operacional permanece pendente; o Bloco 05 continua parcial e os gateways/checkout permanecem no escopo futuro acordado.



## 39. Estado após PR #49 e diagnóstico E2E da PR #50 — 11/12/2026

### Base integrada e CI pós-merge da PR #49

- PR [#49](https://github.com/Alex5762/academia-alunos-crud/pull/49) integrada por squash no commit `d52b44981b7c6007098b4ea62a1c283fb93ddb72`.
- A PR fixou os nove jobs da CI Foundation em `ubuntu-24.04`, evitando a resolução variável de `ubuntu-latest` para uma imagem mais nova incompatível com a instalação APT de `default-mysql-client`.
- CI Foundation pós-merge [run #48678633417](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48678633417): **14/14 jobs aprovados**.
- Playwright pós-merge [run #48678633337](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48678633337): permaneceu **com falha** após a reexecução do job. A primeira tentativa apontou a verificação de rolagem horizontal interna na frequência; a reexecução passou por esse cenário no Chromium, mas terminou com timeout de `page.waitForURL` no Firefox durante o helper de filtros de alunos. WebKit não foi concluído nessa execução sequencial.

### Diagnóstico isolado na PR #50

- PR [#50](https://github.com/Alex5762/academia-alunos-crud/pull/50), branch `test/diagnostico-filtro-firefox`, alterou somente `tests/e2e-fitcontrol.mjs`.
- O helper passou a registrar o navegador e o filtro iniciado; em caso de falha, registra URL, método/destino do formulário, valores dos campos, quantidade de botões submit e estado do documento.
- Na execução da PR #50, Foundation CI concluiu com **14/14 jobs aprovados** e Playwright concluiu com sucesso em **Chromium, Firefox e WebKit**. Os cinco cenários de filtro passaram nos três engines.
- A falha observada após a PR #49 **não se reproduziu** na PR #50. O resultado não identifica a causa original nem demonstra uma correção funcional; portanto, não atribuir a falha a defeito da aplicação ou do navegador sem evidência adicional.
- A PR #50 é uma branch/PR de diagnóstico, não integrada à `main`; seus logs não devem ser contabilizados como validação pós-merge. Não houve alteração de PHP, CSS, migrations ou banco persistente.

### Estado consolidado e limites

- A última base funcional integrada aqui registrada é `d52b44981b7c6007098b4ea62a1c283fb93ddb72` (PR #49).
- A CI Foundation está verde nessa base; o Playwright pós-merge da PR #49 teve falha não reproduzida na execução da PR #50.
- O resultado verde da PR #50 é evidência de que o cenário passou naquela execução, não de que a linha `main` esteja integralmente verde nem de que a instabilidade esteja definitivamente resolvida.
- O Bloco 05 continua parcial: checkout/gateway, recorrência, parcelamento automático e estorno/devolução permanecem fora do escopo acordado.
- O checklist operacional da seção 37 permanece **integralmente pendente até execução e registro no ambiente-alvo**. A VM Muse é volátil e não pode ser presumida disponível ou preservada. XAMPP no notebook não é requisito.

**Próxima etapa recomendada:** antes de qualquer release, reconciliar o Playwright na linha integrada (reexecutar/diagnosticar em uma base atualizada sem incorporar instrumentação temporária sem justificativa) e, separadamente, retomar o preflight da VM Muse somente quando ela estiver disponível. Não executar migrations em banco persistente ou desconhecido.



## 40. Reexecução do Playwright pós-merge da PR #49 — 11/12/2026

- A reexecução do job que havia falhado no workflow Playwright pós-merge da PR #49 (run [#48678633337](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48678633337), job Browser E2E ID `149701578130`) terminou com **success**.
- O log confirmou os cenários de Bloco 04 e Bloco 05 e os fluxos gerais de autenticação/CRUD nos três engines: Chromium, Firefox e WebKit.
- Portanto, a falha anterior do Playwright na linha integrada não se reproduziu nessa nova tentativa. O histórico do workflow continua registrando a tentativa anterior com falha; esta reexecução bem-sucedida deve ser lida como evidência adicional, não como apagamento do histórico.
- A execução bem-sucedida não identifica a causa da falha intermitente nem prova estabilidade sob todas as condições. Não houve alteração de código, migration ou banco para obter esse resultado.

**Estado atualizado:** na base integrada da PR #49, Foundation pós-merge 14/14 e Playwright E2E com reexecução aprovada em Chromium/Firefox/WebKit. A PR #50 continua sendo diagnóstico temporário e não é necessária para explicar o resultado desta reexecução. O checklist de homologação operacional da seção 37 permanece pendente; o Bloco 05 permanece parcial.



## 41. Validação da PR #51 e repetição do Playwright — 12/12/2026

- PR [#51](https://github.com/Alex5762/academia-alunos-crud/pull/51) altera somente esta matriz documental.
- No commit `a87d309e01d407cff80403573eee6fa0a5747f80`, a CI Foundation concluiu com **14/14 jobs aprovados** (run [#48702200517](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48702200517)).
- A primeira tentativa do Playwright (run [#48702200568](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48702200568)) falhou no Chromium na asserção que espera `overflow-x: auto|scroll` no contêiner `.attendance-table-wrap`, com a mensagem “histórico não possui rolagem horizontal interna”. A execução parou antes de rodar Firefox e WebKit.
- O artefato da falha contém uma captura da tela de Frequência após registrar o check-in. A captura não expõe o valor calculado de `overflowX`, nem as dimensões do contêiner, portanto não prova por si só defeito de CSS ou falta de largura na tabela.
- A inspeção da linha integrada confirmou que `attendance.css` declara `.attendance-table-wrap { overflow-x: auto; }`. Não foi feita alteração de CSS, HTML ou aplicação com base apenas nessa falha.
- A reexecução isolada do job (job ID `149705767860`, mesma run #48702200568) concluiu com sucesso. O log confirmou Blocos 04/05 e os fluxos gerais nos três navegadores: **Chromium, Firefox e WebKit**.
- Após a reexecução, a run #48702200568 passou a reportar conclusão **success**. A Foundation permaneceu verde.

**Interpretação:** a asserção de rolagem horizontal falhou uma vez e passou na repetição, assim como o timeout de filtro registrado anteriormente. A causa das falhas intermitentes ainda não está identificada; nenhuma correção funcional foi implementada ou demonstrada. Não classificar o Bloco 04 como defeituoso apenas por esse evento isolado, mas manter a observação em aberto até obter dados diagnósticos em uma nova reprodução.

**Estado:** validações automatizadas da PR #51 concluídas com Foundation 14/14 e Playwright aprovado após reexecução. A PR permanece não mesclada; o checklist operacional da seção 37 permanece pendente e o Bloco 05 continua parcial.



## 42. PR #52 integrada — execução manual da Foundation — 12/12/2026

- PR [#52](https://github.com/Alex5762/academia-alunos-crud/pull/52) integrada por squash no commit `da4ec0d3e9dd452c723d7fd1e80a0098af8493d6`.
- A alteração adicionou `workflow_dispatch` ao workflow Foundation, preservando os gatilhos automáticos de push e pull request.
- Execução manual na `main`, evento `workflow_dispatch`: [run #49015847586](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49015847586), concluída com **14/14 jobs aprovados**.
- A execução validou PHP, segurança, Apache, MySQL 8.0, MariaDB 10.11, migrations, persistência, HTTP e testes financeiros.
- Os bancos utilizados são serviços efêmeros do GitHub Actions; o resultado não valida banco persistente nem infraestrutura externa.

**Estado:** PR #52 integrada; a Foundation pode ser iniciada manualmente pelo GitHub Actions.


## 43. PR #53 integrada — validação consolidada e backup/restore efêmero — 12/12/2026

### Implementação integrada

- PR [#53](https://github.com/Alex5762/academia-alunos-crud/pull/53) integrada por squash no commit `168a6be9ae7b0f864c38e4ac520c9d04247053d1`.
- `.github/workflows/ci.yml` e `.github/workflows/playwright-e2e.yml` agora podem ser chamados como workflows reutilizáveis.
- `.github/workflows/release-validation.yml` executa Foundation, depois Playwright (Chromium, Firefox e WebKit), e publica resumo consolidado PASS/FAIL no GitHub Actions. Pode ser iniciada manualmente ou executada no contexto de pull request.
- `tests/backup-restore-smoke.sh` adiciona um ensaio lógico de backup/restauração exclusivamente em serviço descartável do CI, com guardas de ambiente, schema de restauração isolado, comparação de estrutura/objetos/dados e verificação da cadeia de auditoria SHA-256.
- O smoke test está integrado ao job financeiro para MySQL 8.0 e MariaDB 10.11. O runner Playwright foi alinhado a Ubuntu 24.04 e sua chave de concorrência foi separada para não colidir entre workflow direto e reutilizável.

### Evidência pré-merge

- Foundation: [run #49022064061](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49022064061), **14/14 jobs aprovados**.
- Playwright independente: [run #49022064075](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49022064075), aprovado em Chromium, Firefox e WebKit.
- Release Validation: [run #49022064067](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49022064067), **Overall: PASS**, incluindo Foundation, navegadores e relatório consolidado.
- Nos jobs financeiros, o backup/restore passou em MySQL 8.0 e MariaDB 10.11; os logs confirmaram equivalência dos dados, estrutura/objetos e integridade da auditoria após a restauração.

### Evidência pós-merge na main

- Foundation pós-merge: [run #49035599057](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49035599057), **14/14 jobs aprovados**.
- Playwright pós-merge: [run #49035599083](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49035599083), aprovado em Chromium, Firefox e WebKit.
- Os logs pós-merge dos jobs Block 05, em MySQL e MariaDB, confirmaram novamente: `Backup/restore smoke test: OK`, dados equivalentes e auditoria íntegra após restauração.
- Na validação pós-merge, Foundation e Playwright foram acionados pelos seus gatilhos push independentes. A execução consolidada completa está demonstrada pela run pré-merge #49022064067; não registrar essa run como uma nova execução pós-merge.

### Limites preservados

- O backup criado pelo smoke test é temporário e descartado ao fim do job. Ele comprova que o dump pode ser gerado e restaurado no mesmo serviço descartável, mas **não é backup externo, cópia de produção, política de retenção ou ensaio de disaster recovery**.
- Não foi configurado destino externo, criptografia com chave gerenciada, retenção, agendamento de backups de produção nem alerta de falha.
- A restauração em outro host/conta, com isolamento de rede e cutover, continua sem homologação operacional.
- Backup/restore no CI não substitui backup verificável antes de migrations em banco persistente.
- O Bloco 05 permanece parcial: gateway/checkout, recorrência, parcelamento automático e estorno/devolução seguem fora do escopo integrado acordado.
- O checklist operacional da seção 37 continua pendente nos itens que exigem ambiente persistente, infraestrutura real e aceite do responsável.

**Estado:** PR #53 integrada; Foundation, Playwright e validação consolidada pré-merge aprovados. Backup/restore automatizado validado pós-merge em MySQL 8.0 e MariaDB 10.11, somente em bancos descartáveis. A próxima etapa é definir e documentar o processo operacional de backup externo e recuperação, sem presumir provedor, credenciais, RPO, RTO ou retenção.



## 44. Estado pós-merge das PRs #52 e #53 e plano de fechamento — 12/12/2026

### Estado integrado confirmado

- HEAD de referência: `168a6be9ae7b0f864c38e4ac520c9d04247053d1` (merge squash da PR #53).
- Foundation pós-merge: [run #49035599057](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49035599057), **14/14 jobs success**.
- Playwright pós-merge: [run #49035599083](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49035599083), Chromium/Firefox/WebKit **success**.
- Os logs dos jobs financeiros pós-merge confirmam o smoke test de backup/restore como OK em MySQL 8.0 e MariaDB 10.11, com comparação de dados e auditoria íntegra após restauração.
- A validação consolidada completa da PR #53 foi aprovada antes do merge em [run #49022064067](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49022064067). Pós-merge, os workflows push de Foundation e Playwright foram verificados separadamente; não afirmar que houve uma nova execução consolidada pós-merge.

### Plano de fechamento — separar entrega técnica de implantação

**Pode ser fechado com evidência já disponível:**
- CI Foundation automatizada em MySQL 8.0 e MariaDB 10.11.
- Playwright E2E em Chromium, Firefox e WebKit.
- Workflow consolidado de release com relatório PASS/FAIL.
- Smoke test de backup lógico e restauração em schema isolado descartável, incluindo equivalência de dados/estrutura e verificação da auditoria.

**Ainda exige decisão ou execução externa:**
- Escolher ambiente-alvo e responsável pelo aceite.
- Definir destino de backup externo, gestão de chaves/segredos, frequência, retenção, alertas e controle de acesso.
- Definir metas RPO/RTO com o responsável pelo serviço.
- Executar e registrar restauração em host/ambiente separado, com validação de cutover e rollback.
- Inspecionar banco persistente real, migrations pendentes, contas/perfis e dados legados somente após identificar ambiente autorizado e obter backup verificável.
- Validar HTTPS/proxy, cookies Secure e configuração de proxies confiáveis na infraestrutura de destino.
- Executar smoke tests funcionais e visuais no ambiente-alvo e registrar aceite.
- Decidir explicitamente se gateway/checkout e recursos financeiros avançados fazem parte desta versão ou de uma fase posterior. Até essa decisão, o Bloco 05 é parcial por escopo, não por falha dos testes automatizados.

### Critério honesto de encerramento

A implementação e a suíte automatizada de release estão validadas. O projeto **ainda não deve ser declarado operacionalmente implantado/aceito** enquanto os itens externos acima não forem executados ou formalmente dispensados pelo responsável. Não marcar como concluídos backup externo, disaster recovery, HTTPS real ou homologação em banco persistente com base apenas no GitHub Actions.

**Próxima etapa recomendada:** preparar a política operacional de backup e recuperação como decisão documentada, sem escolher provedor, retenção ou metas por suposição; em paralelo, revisar a documentação pública para que o README reflita o estado real integrado.


## 45. Auditoria final documental — reconciliação do estado integrado — 12/12/2026

### Base e evidências atuais

- Base auditada: `main` em `002f72bdaaecbba34bb3c3c75154b7713c1b43b6` (PR #54, documental).
- Nenhuma PR estava aberta no momento da auditoria.
- Foundation pós-merge da base atual: [run #49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499), **14/14 jobs aprovados**, incluindo MySQL 8.0, MariaDB 10.11, migrations, HTTP, financeiro e smoke test de backup/restore isolado.
- Playwright pós-merge: [run #49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488), aprovado em **Chromium, Firefox e WebKit**.
- A validação consolidada da PR #53 pré-merge teve resultado Overall PASS; na base pós-merge, Foundation e Playwright foram conferidos por seus eventos push independentes. Não registrar o resultado pré-merge como uma nova execução consolidada pós-merge.

### Reconciliações feitas nesta atualização

- Atualizados cabeçalho e resumo executivo para refletir a base atual e as evidências pós-merge recentes.
- Corrigida a seção 6: a primeira camada financeira HTTP/interface está integrada desde a PR #42 e tem cobertura Playwright ampliada pela PR #44. O texto antigo que negava a existência de tela/endpoints foi preservado apenas como nota histórica.
- Preservadas as seções históricas de PRs e falhas/reexecuções anteriores, sem apagar resultados passados nem apresentá-los como estado atual.
- Nenhum código de aplicação, migration, schema ou comportamento funcional foi alterado por esta auditoria.

### Próximos critérios de encerramento

- Definir ambiente-alvo e responsável pelo aceite.
- Confirmar backup externo e procedimento de restauração em ambiente separado, com retenção, controle de acesso e metas RPO/RTO acordadas.
- Inspecionar banco persistente autorizado, estado das migrations, engine, contas/perfis e dados legados antes de qualquer alteração.
- Validar HTTPS/proxy real e cookie Secure na infraestrutura-alvo.
- Executar smoke tests e inspeção visual dos cinco blocos no ambiente-alvo, registrando evidências e limitações aceitas.
- Registrar aceite formal ou dispensa explícita dos itens operacionais não aplicáveis.

**Conclusão:** a implementação integrada e a validação automatizada de release estão aprovadas na base auditada. O projeto ainda não deve ser declarado operacionalmente implantado/aceito enquanto as verificações externas aplicáveis não forem executadas ou formalmente dispensadas. O Bloco 05 permanece parcial por escopo acordado, não por falha da suíte automatizada.


## 46. PR #57 integrada — autorização transacional e validação pós-merge — 13/12/2026

### Integração

- PR [#57](https://github.com/Alex5762/academia-alunos-crud/pull/57) integrada por squash na `main`.
- Commit integrado: `0c67cc2ffd4e68534f6e4e56adb03f954921100f`.
- As operações de criação/cancelamento de matrícula e registro/cancelamento financeiro revalidam a autorização dentro da transação, antes dos locks dos registros de domínio.
- Os testes de revogação concorrente executam os serviços reais `EnrollmentCreationService` e `EnrollmentCancellationService`, observam `LOCK WAIT`, revogam o ator e confirmam negação pelo guard sem gravação parcial.

### Evidência automatizada pós-merge

- Foundation push na `main`: [run #49152889802](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49152889802), **14/14 jobs aprovados**, incluindo MySQL 8.0 e MariaDB 10.11.
- Playwright push na `main`: [run #49152889841](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49152889841). A primeira tentativa falhou no Chromium ao verificar `overflow-x` do histórico de check-ins. O job foi reexecutado sem alteração de código e concluiu com sucesso: [job #151207746097](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49152889841/job/151207746097).
- A execução bem-sucedida percorreu Chromium, Firefox e WebKit. A falha inicial foi preservada como ocorrência intermitente; não foi tratada como aprovação na primeira tentativa.
- Na PR, antes do merge, a suíte de Foundation, Playwright e Release Validation havia passado; a revisão de SonarCloud reportou Quality Gate aprovado e zero novas issues.

### Estado reconciliado

- A autorização transacional da PR #57 está integrada e validada em CI.
- A falha inicial pós-merge do Playwright não se reproduziu na reexecução; não houve alteração de CSS ou do teste para mascarar o resultado.
- CI/Playwright usam ambientes efêmeros e não substituem homologação em banco persistente, HTTPS/proxy real ou aceite operacional.
- A VM Muse foi resetada em sessão posterior: PHP, MariaDB, Apache, datadir e banco descartável não podem ser presumidos disponíveis. A evidência de 06/12 permanece histórica; antes de nova homologação, executar o preflight do runbook e reconstruir o ambiente descartável se necessário.
- A migration 016 está integrada na `main`, mas não foi aplicada na instalação histórica da VM de 06/12. A retomada operacional deve seguir a sequência e o preflight atuais da `main`; não usar a tabela de estado antiga como instrução para omitir a migration 016.

**Conclusão:** PR #57 integrada; Foundation pós-merge 14/14 e Playwright pós-merge aprovado após uma reexecução sem mudança de código. O aceite operacional geral permanece pendente conforme a seção 44.
