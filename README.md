# Academia Alunos CRUD — fundação segura

Projeto acadêmico de Desenvolvimento Web. Esta versão preserva o CRUD original de alunos e acrescenta autenticação individual, autorização por perfil e auditoria transacional.

## Funcionalidades desta etapa

- Login e logout com sessão protegida, token CSRF, expiração e revogação persistente por versão da conta; sessões anteriores não voltam a funcionar após reativação ou troca de senha.
- Primeiro acesso com troca obrigatória de senha.
- Alteração voluntária de senha pelo painel, com revogação das sessões paralelas.
- Perfis Administrador, Gestor e Operador, com autorização verificada no servidor.
- Cadastro e administração de contas individuais.
- Limitação persistente de tentativas de login.
- Auditoria append-only com encadeamento SHA-256.
- CRUD original de alunos protegido por autenticação e permissões.
- Gestão de alunos com status ativo/inativo, filtros por situação e pesquisa por nome, e-mail ou telefone; cada e-mail pertence a um único aluno.
- Inativação/reativação por POST com CSRF, RBAC, transação e auditoria; exclusão física aposentada (HTTP 410).
- Catálogo de planos com rascunhos, ativação/inativação e preservação dos snapshots contratados.
- Matrículas com cálculo temporal, detecção de sobreposição, cancelamento transacional e auditoria.
- Revisão de vínculos legados com evidência, histórico append-only e retificação auditada de vigência.
- Frequência e check-in manual, com validação de elegibilidade, histórico, filtros e indicadores; não inclui biometria, QR code ou controle de acesso físico.
- Financeiro parcial: cobranças vinculadas a matrículas, pagamentos parciais, idempotência, imutabilidade e relatórios; interface e endpoints HTTP integrados pela PR #42, com registro de pagamento e cancelamento elegível. A PR #44 ampliou o Playwright para executar esses dois fluxos pela interface em Chromium, Firefox e WebKit. Gateway/checkout e fluxos financeiros avançados permanecem fora do escopo.

## Tecnologias

PHP 8.2+, PDO, MySQL 8.0 ou MariaDB 10.11, HTML, CSS e JavaScript.

## Validação automatizada de release — estado integrado em 12/12/2026

A branch `main` inclui o workflow manual/consolidado de release em `.github/workflows/release-validation.yml`. Ele encadeia Foundation e Playwright (Chromium, Firefox e WebKit) e publica um resumo PASS/FAIL. Também é possível executar a Foundation manualmente pela aba Actions.

Evidências pós-merge da base atual (`002f72bdaaecbba34bb3c3c75154b7713c1b43b6`, PR #54 documental):
- Foundation: [run #49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499) — 14/14 jobs aprovados.
- Playwright: [run #49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488) — Chromium, Firefox e WebKit aprovados.
- O job financeiro inclui um smoke test de backup/restauração em bancos descartáveis MySQL 8.0 e MariaDB 10.11, comparando dados/estrutura e verificando a cadeia de auditoria após o restore.

**Limite:** esses testes não configuram backup externo, retenção, alertas, restauração em host separado, HTTPS/proxy real nem aceite operacional de banco persistente. Consulte a seção 44 da matriz de rastreabilidade para o plano de fechamento e as pendências externas.

## Ferramentas de QA e como utilizá-las

O guia operacional documenta as ferramentas gratuitas adotadas ou planejadas para validação, seus pré-requisitos, comandos locais, uso no VS Code e integração ao GitHub Actions: [`docs/guia-ferramentas-qa-fitcontrol.md`](docs/guia-ferramentas-qa-fitcontrol.md).

**Nota:** o guia diferencia ferramentas já presentes nos workflows das adoções futuras. Não instalar dependências ou adicionar jobs novos sem seguir a ordem de adoção e revisar os impactos descritos no documento.

## Homologação de referência — VM Muse

A VM Muse é o ambiente de referência para a homologação atual do FitControl. **XAMPP no notebook não é requisito.**

Ambiente validado em 06/12/2026:
- Ubuntu 24.04.5 LTS;
- PHP CLI 8.2.36, com PDO/pdo_mysql e extensões necessárias;
- MariaDB 10.11.14;
- Apache 2.4.58.

A instalação limpa foi aprovada em banco descartável `academia_alunos`, com migrations 001–008 e 015, cadeia de auditoria inicializada e inspeção estrutural concluída. A CI pós-merge da PR #25 também terminou com 13/13 jobs aprovados.

**Limites dessa evidência:** não representa o banco pessoal do notebook Windows, não valida MariaDB 10.4.32, não inclui a migration 016, não registra smoke tests manuais dos Blocos 01/02 e não homologa HTTPS/proxy real.

- Procedimento de retomada e diagnóstico: `docs/runbook-homologacao-vm-muse.md`.
- Evidências detalhadas: `docs/relatorio-homologacao-vm-muse-2026-12-06.md`.
- O runbook XAMPP abaixo fica disponível apenas como alternativa para outro ambiente; não é requisito para esta homologação.

## Alternativa de instalação local (XAMPP)

> Este procedimento é opcional e não é necessário para continuar a homologação na VM Muse. Para o ambiente de referência atual, use `docs/runbook-homologacao-vm-muse.md`.

1. Copie o repositório para `htdocs`.
2. Inicie Apache e MySQL.
3. Para uma instalação nova em banco vazio, importe `banco.sql`. Se o banco já existir ou contiver dados, não importe cegamente: faça backup e inspecione o schema antes de decidir como aplicar as migrations; siga o runbook atualizado em `docs/runbook-homologacao-xampp-fitcontrol.md`.
4. Copie `config/database.local.example.php` para `config/database.local.php` e ajuste host, porta, banco, usuário e senha. O arquivo local real é ignorado pelo Git.
5. Execute as migrations, nesta ordem, pelo terminal na raiz do projeto:
   - `database/migrations/001_authentication_audit.sql`
   - `database/migrations/002_force_password_change.sql`
   - `database/migrations/003_login_rate_limit.sql`
   - `database/migrations/004_student_status.sql`
   - `database/migrations/005_plans_enrollments_schema.sql`
   - `database/migrations/006_import_legacy_review.sql`
   - `database/migrations/007_administrative_roles.sql`
6. Antes da migration 008, grave o marcador histórico:
   `INSERT INTO auditoria (usuario_id, acao, entidade, entidade_id) VALUES (NULL, 'evento_legado_baseline', 'sistema', NULL);`
7. Execute `database/migrations/008_audit_integrity_chain.sql`.
8. Execute `database/migrations/015_student_status_constraint.sql` (MySQL 8.0.16+ ou MariaDB 10.11).
9. Execute `database/migrations/016_student_email_unique.sql` para exigir e-mail exclusivo por aluno.
10. Inicialize e verifique a cadeia:
   `php scripts/inicializar-integridade-auditoria.php`
11. Provisione o primeiro Administrador:
   `php scripts/provisionar-usuario.php`
   Informe nome e e-mail quando solicitado e copie a senha temporária exibida. Ela será solicitada somente no primeiro login.
12. Acesse `http://localhost/academia-alunos-crud/`.

A migration 004 adiciona `alunos.ativo` e preserva os registros existentes como ativos. As migrations 005/006 criam catálogo, matrículas e revisão inicial dos vínculos legados; a 006 preserva o texto original de `alunos.plano` e não inventa matrículas, preços ou vigências. A migration 015 adiciona uma constraint CHECK que só aceita `0` ou `1`. A migration 016 cria uma restrição UNIQUE em `alunos.email`; a consulta inicial lista colisões conforme a collation da coluna e o índice falha se houver duplicidades, sem apagar ou mesclar registros. Resolva os casos manualmente antes de repetir a migration. Execute cada migration uma única vez, na ordem documentada, após backup e inspeção do banco.

### Cuidados obrigatórios antes de liberar o sistema

- **Nome do banco:** `banco.sql` e as migrations atuais usam explicitamente o schema `academia_alunos` (por meio de `CREATE DATABASE` / `USE academia_alunos`). Mantenha `database` no arquivo local e `DB_NAME` no ambiente exatamente como `academia_alunos`. Alterar apenas a configuração da aplicação para outro nome não redireciona as migrations; uma mudança de nome exige ajuste coordenado dos scripts SQL e da configuração.
- **Banco existente:** não trate a sequência de instalação nova como atualização automática. Antes de importar qualquer SQL ou executar migrations em banco com dados, faça backup completo e inspecione tabelas, colunas, índices e triggers. Não repita migrations parcialmente executadas.
- **Engine de alunos:** a migration 005 cria chaves estrangeiras que referenciam `alunos`; confirme que essa tabela usa InnoDB antes de aplicá-la. Consulte `SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'alunos';`. Se o mecanismo não for InnoDB, interrompa a instalação e planeje a conversão com backup e janela controlada; não tente contornar removendo as FKs.
- **Perfis herdados:** a migration `007_administrative_roles.sql` atribui `ADMINISTRADOR` às contas que já existiam em `usuarios` quando a coluna é criada. Antes de abrir o sistema a usuários reais, revise individualmente essas contas e reduza os perfis que não devam ser administrativos, usando o fluxo autorizado da aplicação para preservar a auditoria. Em instalação nova, registre que não havia contas preexistentes antes do provisionamento.
- **Prontidão:** para a homologação de referência, use `docs/runbook-homologacao-vm-muse.md` e `docs/relatorio-homologacao-vm-muse-2026-12-06.md`. O runbook XAMPP é uma alternativa opcional, não um requisito. O checklist `docs/pre-merge-checklist-bloco-01-2026-11-24.md` é um registro histórico de integração. CI verde não substitui verificações do ambiente de destino.

> A migration 008 instala triggers que impedem inserções diretas na tabela de auditoria. Depois dela, eventos devem ser escritos pelo serviço transacional da aplicação. Por isso, o marcador histórico precisa ser criado antes de aplicar essa migration.

## Configuração do banco

- Ambiente local: arquivo não versionado `config/database.local.php`.
- CI/ambiente de produção: variáveis `APP_ENV=production`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD` obrigatórias.
- Nunca versione credenciais reais. Não exponha o projeto ou dados reais; esta é uma base acadêmica.

### HTTPS e cookie de sessão

- Em XAMPP local sem TLS, não defina `TRUSTED_PROXY_IPS`; o cookie de sessão permanece sem `Secure` para permitir o ambiente HTTP local.
- Em produção, publique a aplicação somente por HTTPS. Se TLS terminar em proxy reverso, configure `TRUSTED_PROXY_IPS` com os IPs exatos dos proxies que se conectam diretamente ao PHP, separados por vírgula.
- O proxy confiável deve sobrescrever `X-Forwarded-Proto` com um único valor (`https` ou `http`), nunca acrescentar o valor recebido do cliente. O PHP só considera esse cabeçalho quando `REMOTE_ADDR` corresponde exatamente a um IP configurado.
- Não use curingas, faixas amplas ou endereços de clientes nessa lista. Restrinja também o acesso direto à origem para que o tráfego passe pela borda confiável.
- Valide o IP real visto em `REMOTE_ADDR` no ambiente de implantação antes de liberar o sistema.


## Testes

**Execute testes de persistência e migrations somente em banco descartável, nunca no banco de uso do XAMPP ou em produção.** Os scripts de banco criam fixtures, tabelas temporárias, usuários e eventos de auditoria; alguns usuários de fixture permanecem por causa das FKs append-only. O script `tests/prepare-block-03-test-database.sh` importa o schema base e aplica migrations da fundação, enquanto `tests/migration-block-03.sh` importa o schema e executa migrations 001–008/015 e a carga legada. Eles não são scripts de atualização do banco da aplicação e não devem ser repetidos sobre um banco persistente.

A CI valida sintaxe PHP, política de senha, RBAC, configuração de banco, migrations e integridade transacional em MySQL 8.0 e MariaDB 10.11. Os testes do Bloco 03 cobrem migrations 005/006, compatibilidade InnoDB, preservação/reexecução da carga legada, cálculo temporal, catálogo, criação/cancelamento de matrículas, revisão, retificação, rollback e concorrência. A migration 016 (`database/migrations/016_student_email_unique.sql`) também é exercitada em banco descartável: o fluxo valida colisões existentes antes de criar o índice UNIQUE `uq_alunos_email`, sem apagar ou mesclar registros. O teste `tests/migration-block-03.sh` aplica a migration 016 antes das fixtures legadas de 005/006; `tests/prepare-block-03-test-database.sh` prepara o banco descartável dos testes de domínio com as migrations 015 e 016. A integração HTTP cobre autenticação, CSRF, RBAC, CRUD protegido, unicidade do e-mail no cadastro/edição, catálogo, snapshots, cancelamento, revisão legada e revogação de sessões paralelas.

## Escopo futuro e módulos parciais

Frequência e check-in foram integrados à `main` pela PR #31. O Bloco 05 possui a primeira camada financeira integrada: domínio/persistência, tela `financeiro.php`, endpoints HTTP autenticados para registro idempotente de pagamentos e cancelamento de cobranças elegíveis sem pagamentos, com autenticação, RBAC e CSRF. A PR #44 acrescentou testes Playwright que submetem os formulários e conferem os resultados em Chromium, Firefox e WebKit. Na base atual `002f72bdaaecbba34bb3c3c75154b7713c1b43b6`, a Foundation pós-merge [#49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499) concluiu com 14/14 jobs aprovados e o Playwright [#49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488) passou nos três navegadores. A PR #54 atualizou documentação e evidências, sem alterar código funcional.

O módulo financeiro permanece parcial: gateway/checkout, cobrança recorrente, parcelamento automático e estorno/devolução estão fora do escopo integrado acordado. A homologação operacional em banco persistente também está pendente. Grade fixa de aulas e módulos completos adicionais de dashboard/relatórios permanecem fora da linha integrada e dependem de escopo/revisão próprios. Planos e matrículas pertencem ao Bloco 03.

### Rate limit e auditoria de autenticação

O login bloqueia uma combinação de e-mail normalizado e origem após cinco falhas em uma janela de 15 minutos, por mais 15 minutos. A tabela de tentativas guarda hashes SHA-256; falhas de credenciais que passam pelo bloqueio entram na cadeia append-only como `login_falhou`, sem e-mail ou IP. Um login válido limpa o contador. Registros sem atividade por mais de um dia são removidos.
