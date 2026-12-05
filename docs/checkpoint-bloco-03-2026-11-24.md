# Checkpoint de implementação — Bloco 03: Planos e matrículas

**Data:** 2026-11-24  
**Branch:** `feat/block-03-plans-enrollments`  
**Base:** `main` em `47e9d0cd8126785aa439ed93e981fac71e76532c`  
**Estado:** implementação isolada concluída para revisão; PR #9 em Draft, não integrada.

## Objetivo

Separar o catálogo comercial do texto legado `alunos.plano`, criar histórico de matrículas com snapshots e permitir revisão auditável dos vínculos antigos sem inventar contratos, preços ou vigências.

## Arquivos adicionados nesta branch

### Banco e migrações
- `database/migrations/005_plans_enrollments_schema.sql`
- `database/migrations/006_import_legacy_review.sql`

A migration 005 cria `planos`, `matriculas`, `revisoes_legado`, `controle_importacao_legado` e `revisoes_legado_eventos`. A 006 cria um registro de revisão pendente por aluno existente até o corte inicial de IDs, preserva o texto original e não cria matrículas.

### Serviços de domínio
- `PlanManagementService`
- `EnrollmentCreationService`
- `EnrollmentCancellationService`
- `EnrollmentPeriodCalculator`
- `EnrollmentInterval`
- `EnrollmentStatus`
- `LegacyReviewDecisionService`
- `LegacyEnrollmentRectificationService`

Os serviços usam transações próprias, locks e auditoria pela cadeia já integrada na fundação. O cálculo temporal usa `America/Sao_Paulo` para regras de calendário e persiste instantes em UTC.

### Interfaces e endpoints
- `planos.php`, `salvar-plano.php`, `gerenciar-plano.php`
- `cancelar-matricula.php`
- `revisoes-legado.php`, `salvar-revisao-legado.php`
- `retificar-vigencia-legado.php`, `salvar-retificacao-legado.php`
- atualização de `detalhes-aluno.php` para exibir histórico operacional
- atualização de `index.php` para expor links conforme RBAC

### Testes e CI
- Testes de cálculo temporal, intervalos e estados.
- Testes de catálogo, criação/cancelamento, concorrência, revisão e retificação.
- `tests/migration-block-03.sh` valida migrations 005/006, preservação do texto legado, corte de importação, reexecução e compatibilidade de InnoDB.
- `tests/prepare-block-03-test-database.sh` prepara banco descartável para testes de serviço.
- Workflow ampliado com jobs matriciais para migrations e serviços em MySQL 8.0 e MariaDB 10.11.

## Isolamento do Bloco 05 — Financeiro

A implementação encontrada na antiga PR #1 acoplava a criação de matrícula à criação automática de uma cobrança na tabela `cobrancas`. Esse acoplamento foi removido de `EnrollmentCreationService` nesta extração.

**Contrato atual do Bloco 03:** criar a matrícula, persistir o snapshot e registrar `matricula_criada` atomicamente. Não criar cobrança e não depender de tabelas ou serviços financeiros. A integração de cobrança deverá ocorrer em etapa própria do Bloco 05, com seus testes e transação coordenadora.

O teste `tests/database-enrollment-creation.php` também foi adaptado para não criar nem consultar `cobrancas`.

## Ordem proposta de migrations

`001 → 002 → 003 → 004 → 005 → 006 → 007 → marcador histórico → 008 → 015`.

Essa ordem precisa continuar sincronizada entre README, scripts e CI. A sequência de migrations do Bloco 03 é testada em banco descartável; não foi executada no XAMPP nem em banco real.

## Validação automatizada confirmada

**CI da PR #9:** run [#45482239964](https://github.com/Alex5762/academia-alunos-crud/actions/runs/45482239964), concluído com sucesso em 2026-11-24 — **12/12 jobs aprovados**.

- PHP quality e sintaxe: sucesso.
- Migrations 005/006: MySQL 8.0 e MariaDB 10.11 aprovados.
- Domínio, catálogo, criação/cancelamento, revisão, retificação e concorrência: MySQL 8.0 e MariaDB 10.11 aprovados.
- Integração HTTP da fundação: sucesso.
- Integração HTTP do Bloco 03: catálogo, criação/ativação de plano, contratação, snapshot, auditoria, cancelamento, ausência de dependência financeira e fila de revisão aprovados.
- Regressão do Bloco 02 e proteção Apache: sucesso.

## Pendências antes de retirar a PR do Draft

- [x] Confirmar que todos os arquivos adicionados estão no diff da branch.
- [x] Revisar as páginas e endpoints, incluindo autorização, CSRF, método HTTP e redirecionamentos em CI.
- [x] Testes HTTP para catálogo, contratação, cancelamento e fila de revisão.
- [x] Novos jobs CI em MySQL 8.0 e MariaDB 10.11.
- [x] Testes de banco executados em sequência nos dois motores.
- [ ] Fazer revisão final do diff completo, arquivo a arquivo.
- [ ] Conferir a experiência visual em navegador e dispositivo físico.
- [ ] Quando o computador estiver disponível: backup verificável, inspeção do schema real e smoke test no XAMPP.
- [ ] Atualizar a sequência operacional final após revisão.
- [ ] Não mesclar sem autorização explícita.

## Limites de validação

A CI, quando aprovada, comprovará somente os bancos efêmeros e os navegadores cobertos pelos testes automatizados. Continuam pendentes backup verificável, inspeção do schema/versão/engine e aplicação controlada no XAMPP, além de smoke tests manuais e inspeção física em dispositivo.

A antiga PR #1 permanece Draft e não deve ser mesclada em massa.


## Atualização da revisão final — 2026-11-24

### Correções de integridade e validação

- A confirmação/reconfirmação de vínculo LEGADO compara os campos opcionais comprovados com o snapshot existente. Campos omitidos preservam o histórico; valores divergentes são rejeitados. Retificação continua sendo fluxo separado.
- Testes de regressão cobrem tentativa de introduzir preço divergente tanto na repetição idempotente quanto na reconfirmação após reabertura.
- `EnrollmentCancellationService` valida no domínio motivo de cancelamento UTF-8 válido e com até 255 caracteres, alinhado à migration. Teste usa coluna `VARCHAR(255)` e cobre motivo acima do limite.
- `LegacyReviewDecisionService` valida observações UTF-8 e limite de 65.535 bytes do campo TEXT. Testes cobrem valor acima do limite e UTF-8 inválido.
- A regra `LEGADO_SEM_VIGENCIA` foi mantida: significa ausência de matrícula LEGADO efetivamente vigente no instante da decisão; uma matrícula futura não é vigente ainda. A interface já descreve a decisão como “Sem contrato vigente”.

### Permissões nas interfaces

- `detalhes-aluno.php`: ações de criar e cancelar matrícula são exibidas somente quando o usuário possui `enrollments.create` e `enrollments.cancel`, respectivamente.
- `revisoes-legado.php`: formulário de decisão depende de `legacy.review`; link de retificação depende de `legacy.rectify`. A autorização nos endpoints permanece obrigatória.

### Commits desta rodada

- `ae16480` — proteger snapshots históricos em reconfirmações legadas.
- `c536a7c` — testes de divergência do snapshot.
- `584cb19` — validar motivo de cancelamento no domínio.
- `baf976e` — teste do limite do motivo.
- `611bcd7` — alinhar ações de matrícula às permissões visuais.
- `6d68ee4` — ocultar ações de revisão sem permissão.
- `10b5c3b` — validar tamanho e UTF-8 das observações legadas.
- `66f827a` — testes de limite e UTF-8 das observações.
- `400e1be` — ocultar o formulário de nova matrícula quando o usuário acessa manualmente a URL sem `enrollments.create`.

### CI e estado da PR

- A execução `45484910188`, no commit `baf976e`, concluiu com 12/12 jobs aprovados.
- Após os ajustes de interface e observações, a execução `45485885670` foi criada para o commit `66f827a` e está pendente/iniciando. Não considerar as últimas alterações validadas até todos os 12 jobs concluírem com sucesso.
- PR #9 continua aberta em Draft, base `main`, sem merge.
- Último commit conhecido: `400e1bacea73469c118cc99b72a744efcb117d53`.
- A execução `45485962808` foi iniciada para o checkpoint `5c61d27`, anterior ao último ajuste de permissão; não a considerar validação final do commit atual. Aguardar nova execução associada ao HEAD atualizado.

### Próximos passos

1. Aguardar e conferir os 12 jobs da CI no commit `66f827a`.
2. Concluir a revisão do diff completo, arquivo por arquivo, com foco em interfaces, endpoints e testes HTTP.
3. Atualizar descrição/checklist da PR com o resultado final.
4. Manter inspeção visual, backup, schema real e smoke test no XAMPP pendentes até acesso ao computador.
5. Não retirar a PR do Draft nem mesclar sem revisão completa e autorização explícita.


---

## ## Atualização de continuidade — CI final e RBAC HTTP — 2026-11-24

### Estado confirmado no GitHub

- HEAD da PR #9: `b5d56288ff3815f329c477da5e07288a0e541d06`.
- PR #9: aberta, Draft, base `main`, sem merge.
- A execução `45488596825`, associada exatamente ao HEAD acima, concluiu com sucesso: **12/12 jobs aprovados**.
- A execução anterior `45487776063`, no commit `1fd6d17`, também concluiu com 12/12.
- A falha anterior `45486063860` ocorreu porque o teste de UTF-8 inválido enviava a string literal `\\xB1`; o caso foi corrigido para `chr(0xB1)`. A nova CI aprovou o caso corrigido nos dois bancos.

### Cobertura HTTP de RBAC ampliada

- Commit `47f6638`: `tests/foundation-http.sh` passou a autenticar um perfil OPERADOR e verificar que ele pode consultar planos e criar/cancelar matrículas.
- O mesmo cenário verifica HTTP 403 para criar/alterar planos e para visualizar/decidir/abrir retificação de vínculos legados.
- O teste verifica que as tentativas negadas não alteram o catálogo nem a situação do plano.
- Commit `b5d5628`: acrescenta também tentativa POST ao endpoint `salvar-retificacao-legado.php`, que deve retornar HTTP 403 para OPERADOR.
- A execução `45488596825` aprovou a integração HTTP do Bloco 03 com o cenário ampliado.

### Revisão estática adicional

- Foram inspecionados os fluxos de formulário e apresentação de `planos.php`, `detalhes-aluno.php`, `revisoes-legado.php` e `retificar-vigencia-legado.php`, além dos serviços de catálogo, criação, cancelamento, revisão e retificação.
- Saídas de dados de alunos, planos, fontes e observações são escapadas na renderização HTML.
- Os endpoints de mutação revisados exigem POST, autenticação, permissão RBAC e CSRF.
- Não foi identificado novo blocker nesta passada estática.
- A revisão completa de todos os 39 arquivos ainda não está encerrada; não marcar a PR como pronta para merge somente com base nesta amostra.

### Pendências preservadas

1. Terminar a leitura integral do diff dos 39 arquivos e reconciliar o checklist/descrição da PR.
2. Inspeção visual em navegador e dispositivo físico.
3. No computador/XAMPP: backup verificável, inspeção do schema real e engine das tabelas, execução controlada das migrations e smoke test.
4. Manter a PR em Draft e não mesclar sem autorização explícita.

**Link da CI aprovada no HEAD atual:** https://github.com/Alex5762/academia-alunos-crud/actions/runs/45488596825


---

## Atualização de continuidade — CSS e manutenção dos testes — 2026-11-24

### CSS

- Foi identificado que o final de `style.css` continha quatro blocos sem fechamento: media query da retificação, `.flash-check`, `.settings-card-heading p` e `.button-danger:hover`.
- Commit `dd99da1`: fechamento dos blocos e complementação das regras afetadas.
- Commit `9763709`: etapa `Validate CSS block structure` adicionada ao job de qualidade, comparando a quantidade de chaves de abertura/fechamento.
- Verificação estática no HEAD `9763709`: 248 chaves de abertura e 248 de fechamento.
- CI `45490231780`, associada ao commit `9763709`: **12/12 jobs aprovados**.

### Manutenção dos fixtures

- Commits `c871a70` e `bc7f34d`: remoção de blocos vazios `if ($actorId !== null)`, remoção de bloco de limpeza sem uso/variável `legacyEnrollmentIds`, comentários explicando por que o usuário de auditoria permanece no banco descartável e correções de indentação nos blocos `finally`.
- A auditoria é append-only e sua FK usa `ON DELETE RESTRICT`; portanto, usuários de fixture com eventos vinculados não devem ser apagados. Os testes devem ser executados apenas em banco descartável, nunca em banco de aplicação.
- O endpoint e o serviço de cancelamento foram conferidos novamente: ambos validam UTF-8 e limite de 255 caracteres, alinhado a `motivo_cancelamento VARCHAR(255)`.

### Estado no momento deste checkpoint

- HEAD da branch: `bc7f34de676fdf99815637e0f73a2fd78cdb694c`.
- PR #9: aberta, Draft, base `main`, não integrada.
- CI `45491404616` foi criada para o commit `bc7f34d`; estava pendente na última consulta. A CI verde de `9763709` não substitui a validação deste HEAD.
- Revisão estática ainda não encerrada: continuar diff completo, com foco em testes de concorrência, endpoints e experiência visual.
- Pendentes fora da CI: inspeção visual em navegador/dispositivo físico e, quando houver computador, backup verificável, inspeção de schema/engine real, aplicação controlada no XAMPP e smoke tests.
- Não retirar a PR do Draft nem mesclar sem revisão completa e autorização explícita.


### Complemento da revisão de interfaces e testes — 2026-11-24

- Commit `5c7d9bb`: a busca de vínculos legados agora valida UTF-8 e limita a 120 caracteres Unicode, sem cortar uma sequência multibyte no meio como ocorria com `substr` baseado em bytes.
- Commit `3df28fb`: removidos os últimos blocos vazios encontrados na varredura dos 19 testes PHP. A varredura posterior não encontrou mais blocos `if` vazios.
- Commit `aaecda0`: texto de ajuda da revisão esclarece que, na primeira confirmação, dados opcionais não comprovados ficam nulos; na reconfirmação, snapshots já registrados são preservados.
- A revisão dos endpoints de plano, revisão e retificação confirmou POST, autenticação, RBAC, CSRF, validação dos campos e revalidação transacional no serviço. A saída dinâmica inspecionada é escapada.
- A CI `45490231780` continua sendo a validação aprovada do commit `9763709`. A execução `45491822251` foi iniciada para `3df28fb`; ainda não valida o commit posterior `aaecda0`.
- HEAD antes desta atualização documental: `aaecda07727ecb50ad928ebc26135a9722eb36a2`. Aguardar a CI do HEAD final após esta atualização.


### Resultado da CI do checkpoint — 2026-11-24

- Run `45491951646`, associado exatamente ao commit `07e96f0b8e12e5271171eca9b4544906302e50d9`, concluiu com sucesso: **12/12 jobs aprovados**.
- A aprovação inclui PHP quality, verificação estrutural do CSS, migrations 005/006 em MySQL 8.0 e MariaDB 10.11, testes de domínio/persistência/concorrência nos dois motores, integrações HTTP e proteção Apache.
- A revisão estática dos serviços transacionais e dos endpoints de planos, matrículas, revisão e retificação não identificou blocker adicional nesta passada.
- Grupos de banco/migrations, domínio/catálogo e transações/auditoria estão aprovados na revisão estática. Interfaces/endpoints também passaram na revisão estática; a inspeção visual em navegador/dispositivo continua pendente.
- **A revisão linha a linha do diff completo dos 39 arquivos ainda não está encerrada.** Não retirar a PR do Draft com base somente na CI ou nesta passada.
- HEAD validado: `07e96f0b8e12e5271171eca9b4544906302e50d9`. Se novos commits forem adicionados, exigir nova CI verde no novo HEAD.


### Confirmação posterior — CI no HEAD documental — 2026-11-24

- A execução `45492245921`, associada exatamente ao HEAD `177f59b70b89e1f1645002f601ed9437a9eb60fd`, concluiu com sucesso: **12/12 jobs aprovados**.
- Nenhum job falhou. A aprovação cobre também as alterações documentais mais recentes.
- A PR #9 permanece aberta, em Draft, sem merge.
- A revisão estática dos grupos de banco/migrations, domínio/catálogo, transações/auditoria e endpoints/interfaces foi concluída nesta passada. A revisão linha a linha do diff completo dos 39 arquivos e a inspeção visual em navegador/dispositivo ainda não foram encerradas.
- Validações locais no XAMPP continuam pendentes até o usuário ter acesso ao computador; não aplicar migrations em banco real sem backup e inspeção prévia.


### Continuidade da revisão — README, engine InnoDB, acessibilidade e CI — 2026-11-25

- Commit `c705105`: README alinhado ao escopo real do Bloco 03; frequência, financeiro, grade, dashboard e relatórios permanecem no escopo futuro.
- O README agora documenta explicitamente que `alunos` precisa utilizar InnoDB antes da migration 005, por causa das chaves estrangeiras do Bloco 03, e apresenta a consulta de verificação em `information_schema.TABLES`.
- Commit `4931bb5`: `tests/migration-block-03.sh` verifica que `alunos` está em InnoDB e interrompe a preparação caso o pré-requisito não seja atendido, antes da migration 005.
- Commit `5f16a9c`: CSS respeita `prefers-reduced-motion: reduce`, removendo transições e deslocamentos de hover dos componentes interativos afetados.
- Revisão estrutural do CSS após o ajuste: 251 chaves de abertura e 251 de fechamento; regra de movimento reduzido presente.
- A execução `45537399210`, associada exatamente ao HEAD `5f16a9cec3f2812f224ae5c1e05df13824b5e7f0`, concluiu com **12/12 jobs aprovados**.
- A revisão do diff confirmou 39 arquivos alterados. Ainda não declarar encerrada a revisão linha a linha de todos os arquivos; inspeção visual em navegador/dispositivo e validação local/XAMPP permanecem pendentes.
- PR #9 segue aberta em Draft, base `main`, sem merge. Qualquer commit posterior exige nova CI verde no HEAD correspondente.


### Regressões de legado e cancelamento — 2026-11-25

- Commit `630fc2f`: ampliados os testes de `LegacyReviewDecisionService`, `EnrollmentCancellationService` e integração HTTP.
- O teste de revisão agora comprova que `LEGADO_SEM_VIGENCIA` significa ausência de contrato vigente no instante da decisão: uma matrícula LEGADO futura é preservada sem alteração, sem ser confundida com contrato ativo.
- O teste de snapshot cria uma matrícula LEGADO com preço, duração, unidade e dia de referência preenchidos; repetições com divergência em cada campo são rejeitadas, repetição idêntica é idempotente e a reconfirmação após reabrir a revisão deve reutilizar o mesmo registro.
- A primeira execução ampliada, `45540706888`, encontrou uma falha real no caminho de reconfirmação: a consulta de matrículas bloqueadas não selecionava `dia_referencia_calendario`, embora o comparador precisasse desse campo.
- Commit `8b7fe01`: incluído `dia_referencia_calendario` na consulta `SELECT ... FOR UPDATE` de matrículas do aluno usada na reconfirmação. A falha foi corrigida na origem, mantendo os testes de regressão.
- Testes de cancelamento agora aceitam 255 caracteres Unicode multibyte e rejeitam 256, verificando que a rejeição não altera o motivo nem duplica auditoria. A integração HTTP testa o mesmo limite e verifica `CHAR_LENGTH` e `LENGTH` no banco.
- CI `45540843236`, associada exatamente ao commit `8b7fe01238a21478382d141ca1e28ba69cb6928c`, concluiu com sucesso: **12/12 jobs aprovados**, incluindo MySQL 8.0 e MariaDB 10.11.
- PR #9 permanece aberta em Draft, sem merge. O checkpoint documental atualizado gera nova execução de CI; exigir aprovação no HEAD documental final.


### Revisão estática complementar — migrations, domínio e camada web — 2026-11-25

- A CI `45541030978`, vinculada exatamente ao HEAD `2bdb7363423562a4a19088e06558bb92fcfd9d66`, concluiu com sucesso: **12/12 jobs aprovados**.
- Migrations 005/006 conferidas contra `banco.sql`: `alunos.id` é `INT UNSIGNED`, `alunos.plano` é `VARCHAR(40)`, e `revisoes_legado.plano_texto_original` preserva o mesmo limite. As FKs de aluno/usuário/plano são compatíveis com os tipos de origem; tabelas novas são InnoDB.
- Migration 006 mantém o corte inicial de IDs, cria revisões pendentes sem evidência inventada e não cria matrículas. A reexecução preserva decisões humanas e não inclui alunos cadastrados depois do corte.
- Scripts de preparação dos testes foram conferidos: o ambiente de serviço prepara a fundação e a cadeia de auditoria sem aplicar 005/006; os testes de migration executam 005/006 em bancos descartáveis separados.
- Serviços de catálogo, criação, cancelamento, decisão de revisão e retificação foram revisados quanto a transações, locks, validação, snapshots e auditoria atômica.
- Cálculo temporal e testes conferidos: intervalos semiabertos, adjacência, sobreposição, cancelamento, dias/semanas/meses, último dia do mês, ano bissexto e transição histórica de horário civil.
- Endpoints e telas revisados: métodos HTTP, autenticação, RBAC, CSRF, validação de tipos recebidos, consultas parametrizadas e escape da saída dinâmica. O helper `validarId` limita os IDs a `INT UNSIGNED`; isso corresponde a `alunos` e `planos`, mas é um teto mais baixo que o tipo `BIGINT UNSIGNED` usado em matrículas/revisões. O limite é extremamente distante para a escala esperada, mas deve ser considerado se o projeto evoluir para volumes acima de 4.294.967.295 registros.
- Não foi identificado novo bloqueador funcional nesta passada estática.
- Ainda pendentes: inspeção visual real em navegador/dispositivo; backup verificável, inspeção do banco/engine existente, aplicação controlada das migrations e smoke test no XAMPP; conferir CI no novo HEAD depois desta atualização documental.
- PR #9 continua aberta em Draft, base `main`, sem merge. Não declarar o Bloco 03 pronto para integração até concluir a validação visual/local e a revisão final do checklist.


### Segurança operacional dos testes — 2026-11-25

- O README foi atualizado para destacar que os scripts de persistência/migration devem ser executados somente em banco descartável. Eles criam fixtures, tabelas temporárias e eventos de auditoria; parte dos usuários de fixture permanece por causa das FKs append-only.
- `tests/prepare-block-03-test-database.sh` importa o schema base e aplica migrations de fundação, sem instalar 005/006; `tests/migration-block-03.sh` prepara um banco limpo e executa migrations 001–008/015, inclusive a carga legada. Nenhum desses scripts é um atualizador seguro para banco de uso do XAMPP.
- A validação operacional local permanece pendente: não foram executados scripts, migrations, backups nem alterações no banco do usuário.
- CI do HEAD anterior `674c122`: run `45542602990`, **12/12 jobs aprovados**. Esta atualização documental cria novo HEAD e exige nova CI.
- PR #9 permanece aberta em Draft, base `main`, sem merge.


### Revisão de configuração e proteção do webroot — 2026-11-25

- A CI `45543422409`, associada exatamente ao HEAD `250d412c8ddb8acaa17254acea0b3853371bfb4a`, concluiu com **12/12 jobs aprovados**.
- Revisados `DatabaseConfig.php`, `conexao.php`, `.gitignore`, `config/database.local.example.php` e regras Apache de raiz e diretórios.
- A configuração de produção exige explicitamente `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD`; senha vazia só é aceita em modo local declarado.
- `config/database.local.php` está excluído do Git. Nenhum segredo local foi incluído na branch.
- `config`, `database`, `scripts`, `src`, `tests`, `docs` e `.github` possuem bloqueio Apache. O teste `tests/webroot-protection.sh` verifica arquivos SQL, configuração, scripts CLI, código-fonte, testes, documentação e metadados Git, incluindo caminhos codificados.
- `scripts/provisionar-usuario.php` e `scripts/inicializar-integridade-auditoria.php` rejeitam execução fora de CLI antes de conectar ao banco.
- O provisionamento gera senha temporária aleatória, grava apenas o hash, registra evento de auditoria e não imprime a senha nos logs do workflow. O harness mantém o valor somente em arquivo temporário/ambiente do job e remove o diretório temporário no encerramento.
- Não foi identificado bloqueador adicional nesta revisão de configuração e segurança.
- A PR #9 continua aberta em Draft, sem merge. A validação local no XAMPP e a inspeção visual permanecem pendentes.


### Concorrência e cadeia de auditoria — 2026-11-25

- CI do HEAD anterior `284334e`: execução `45544097947`, **12/12 jobs aprovados**.
- Revisados os testes de disputa por matrícula, exclusão de plano, decisão/retificação legada em ambas as ordens e append concorrente da auditoria.
- Os serviços mantêm ordem de locks documentada (aluno → plano/revisão/matrículas conforme operação), transações e auditoria atômica. Os testes de disputa usam conexões/processos independentes e tabelas/fixtures descartáveis.
- Revisada a cadeia SHA-256: lock da linha de estado serializa escritores; evento, hash e atualização do estado compartilham a transação; triggers impedem inserção direta, update e delete fora do registrador; testes cobrem rollback, adulteração bloqueada, verificação e append paralelo.
- Melhoria aplicada no teste `tests/database-audit-integrity.php` (commit `e544f36`): os quatro workers emitem um sinal de início enquanto a conexão principal mantém o lock da linha de estado; o processo principal só libera o lock depois de receber os quatro sinais. O teste aguarda a confirmação de conclusão de cada worker e exige exatamente quatro hashes adicionais. Isso estabelece uma barreira de início entre os processos; não mede individualmente o tempo que cada worker passou aguardando o lock.
- A primeira versão da barreira tinha sinais IPC com quebras de linha escapadas duas vezes. Corrigido no commit `8b1c6d1`, com `\n` real nos sinais e comparações.
- A execução `45544813955`, no HEAD documental `d8798c3` (que contém a correção `8b1c6d1`), concluiu com **12/12 jobs aprovados** em 2026-11-25. Incluiu os testes de cadeia SHA-256, rollback, triggers append-only e concorrência no MySQL 8.0, além dos testes MariaDB 10.11 e integração HTTP.
- A cadeia SHA-256 e os triggers são controles de integridade contra gravações fora do fluxo normal e adulterações acidentais. A variável de sessão `@fitcontrol_audit_chain_write` é um gate controlado pelo cliente SQL; portanto, a solução não é inviolável contra alguém com credenciais privilegiadas do banco. Para resistência a comprometimento das credenciais, seria necessário evoluir o modelo de privilégios (por exemplo, conta de aplicação sem DML direto e escrita encapsulada em procedimento com privilégios controlados).
- Nenhuma migration, dado do banco local ou configuração de produção foi alterada nesta revisão.
- PR #9 permanece aberta em Draft, sem merge. Validação XAMPP/visual ainda pendente.


### Fechamento da revisão de concorrência e auditoria — 2026-11-25

- HEAD revisado: `d8798c3153a6c2c7bf70f62648da08758171dbaa`.
- CI `45544813955`: **12/12 jobs aprovados**, sem falhas. A execução inclui MySQL 8.0, MariaDB 10.11, migrations, domínio/persistência, integração HTTP, testes de concorrência e proteção do webroot.
- O teste de auditoria agora sincroniza o início dos quatro workers por sinais IPC antes de liberar o lock da linha de estado. Os workers concluem o append e o teste exige quatro hashes novos. O teste não mede o tempo individual de espera pelo lock; essa é uma possível melhoria de robustez, não um defeito funcional demonstrado.
- Limite do modelo de integridade documentado: os triggers usam a variável de sessão `@fitcontrol_audit_chain_write`, que pode ser definida pelo cliente SQL. O mecanismo detecta e bloqueia operações fora do fluxo normal, mas não oferece proteção absoluta contra credenciais privilegiadas/comprometidas do banco. Para esse cenário, recomenda-se evoluir privilégios e encapsular escrita em procedimento controlado.
- Revisão estática de concorrência, transações e auditoria concluída sem novo bloqueador funcional.
- Permanecem pendentes somente validações operacionais/visuais no ambiente do usuário: backup verificável, engine InnoDB, aplicação controlada das migrations, smoke test e inspeção visual.
- PR #9 continua aberta em Draft, base `main`, sem merge. A atualização deste checkpoint cria novo HEAD e exige CI final correspondente.


### Reconciliação final do diff e do estado da PR — 2026-11-25

- A listagem atual da PR #9 contém **40 arquivos alterados**. Referências a 39 arquivos nas seções históricas deste checkpoint correspondem a contagens anteriores e estão superadas.
- O inventário dos 40 caminhos foi comparado com a lista do GitHub. A revisão estática cruzada cobriu migrations 005/006, serviços de domínio, transações e auditoria, endpoints/telas, testes temporais, persistência, concorrência, integração HTTP, configuração, webroot, CSS e workflow.
- Não foi identificado novo bloqueador funcional na revisão estática complementar. A revisão estática não substitui inspeção visual real nem validação operacional no ambiente do usuário.
- CI `45545044728`, associada exatamente ao HEAD `58c9d4bfbe9d35aeb09e40a2260cf615e0ca5f5e`, concluiu com **12/12 jobs aprovados**.
- Limitação documentada da cadeia de auditoria: o gate de trigger usa variável de sessão definida pelo cliente SQL; portanto, não é uma defesa absoluta contra credenciais privilegiadas do banco. Para esse cenário, seria necessário restringir privilégios da conta da aplicação e encapsular a escrita.
- Pendências operacionais: inspeção visual em navegador/dispositivo; backup verificável do banco local; confirmação de InnoDB em `alunos`; aplicação controlada das migrations 005/006 somente depois de inspecionar o schema e o backup; smoke test dos fluxos de plano, matrícula, revisão e retificação.
- Estado atual: PR #9 aberta, Draft, base `main`, sem merge. O inventário estático está consolidado; a integração permanece bloqueada até a validação visual/operacional e autorização explícita.


### Remediação pós-homologação — 2026-12-04

- Decisão de negócio confirmada: o e-mail deve ser único por aluno.
- Branch isolada: `fix/student-email-uniqueness`, baseada no `main` em `d92bc4d0a0c593e5f884987a99c00e783523c790`.
- Migration 016 criada com preflight e índice UNIQUE `uq_alunos_email`; nenhum registro é apagado, mesclado ou reescrito automaticamente quando há colisões.
- `salvar.php` valida duplicidade no cadastro/edição, desconsidera o próprio aluno na edição e traduz a violação concorrente do índice em mensagem de validação.
- Testes incluem duplicidade case-insensitive, preservação dos registros quando a migration encontra colisões, rejeição direta de INSERT/UPDATE duplicados, cadastro HTTP duplicado, edição mantendo o próprio e-mail e edição tentando assumir e-mail de outro aluno.
- A migration 016 foi validada em MySQL 8.0 e MariaDB 10.11. Execução CI `47468197391`, HEAD `8a1e78cc059c11a4d2dec1543eacd856f9020089`: **12/12 jobs aprovados**.
- Documentação de instalação e do Bloco 02 atualizada com a ordem da migration 016 e o procedimento para resolver colisões antigas.
- PR #12 permanece aberta em Draft, base `main`. Nenhum merge foi realizado; nenhuma alteração foi feita no banco local/real. A integração aguarda revisão final e autorização explícita.


## Registro pós-merge — PR #12 — 2026-12-05

Esta seção atualiza o estado anterior da remediação pós-homologação, que descrevia a PR #12 ainda aberta em Draft.

### Integração confirmada

- PR #12 — `fix: enforce unique student email`: **fechada e mesclada**.
- Branch integrada: `fix/student-email-uniqueness`.
- HEAD da PR: `9bf4e0c0c4e6cd22c433596924a11f3a921ce0b1`.
- Base anterior: `d92bc4d0a0c593e5f884987a99c00e783523c790`.
- Commit de merge: `b9befed7f266cfb9db16a4e5b9231e0977e3bbd2`.
- A consulta direta à referência `main` confirmou que ela aponta exatamente para o commit de merge acima.
- CI da PR no HEAD exato: run `47468778042`, **12/12 jobs aprovados**.
- CI pós-merge no commit de merge: run `47470711462`, **12/12 jobs aprovados**, incluindo MySQL 8.0, MariaDB 10.11, integração HTTP, qualidade PHP, migrations e proteção Apache.
- A branch `main` continua protegida. Os checks obrigatórios consultados incluem Apache webroot protection, Foundation HTTP integration (MySQL 8.0), Foundation database (MariaDB 10.11), Foundation database (MySQL 8.0) e PHP quality and unit tests.

### Estado operacional do banco

- A migration `016_student_email_unique.sql` está integrada e validada em bancos descartáveis MySQL 8.0 e MariaDB 10.11.
- A migration lista colisões de e-mail segundo a collation da coluna e tenta criar o índice UNIQUE `uq_alunos_email`. Se houver duplicidades, o comando falha sem apagar, mesclar ou reescrever alunos.
- Nenhuma migration foi executada no XAMPP/local ou em banco de produção/destino durante esta integração.
- Nenhum backup local foi criado ou validado nesta etapa.
- A CI verde não substitui inspeção do banco existente, backup verificável, conferência de versão/engine e smoke tests no ambiente alvo.

### Próxima fase — homologação controlada da migration 016

- [x] Confirmar PR #12 mesclada.
- [x] Confirmar que `main` aponta para o commit de merge.
- [x] Confirmar CI 12/12 no HEAD da PR.
- [x] Confirmar CI pós-merge 12/12 no commit de merge.
- [ ] Atualizar o clone local a partir de `main` e conferir o SHA antes de testar.
- [ ] Confirmar que o servidor de banco atende à versão documentada: MySQL 8.0 ou MariaDB 10.11.
- [ ] Identificar explicitamente o ambiente e confirmar que o alvo não é produção ou banco compartilhado sem autorização.
- [ ] Fazer backup completo de `academia_alunos`, fora do webroot, e comprovar que pode ser lido/restaurado em ambiente de teste.
- [ ] Inspecionar schema, tabela `alunos`, coluna `email`, collation, índices existentes e engine antes de qualquer alteração.
- [ ] Executar somente a consulta de preflight de duplicidades da migration 016 e registrar o resultado, sem executar ainda o `ALTER TABLE`.
- [ ] Se houver colisões, identificar os registros e decidir manualmente como corrigi-los; não apagar/mesclar automaticamente nem prosseguir para o índice.
- [ ] Somente após backup verificável, preflight sem colisões e autorização explícita, aplicar a migration 016 uma única vez.
- [ ] Confirmar a existência do índice UNIQUE `uq_alunos_email` e validar cadastro/edição no ambiente alvo.
- [ ] Registrar evidências e resultado em novo checkpoint.

**Regra de segurança:** não executar os scripts de teste `tests/migration-block-03.sh` ou `tests/prepare-block-03-test-database.sh` no banco real/XAMPP. Eles preparam bancos descartáveis e podem importar schema, criar fixtures e executar diversas migrations. Para o ambiente existente, seguir o procedimento controlado acima.

**Estado:** integração de código e CI pós-merge concluídas. A homologação operacional da migration 016 continua pendente; nenhum banco local/real foi alterado por esta etapa.
