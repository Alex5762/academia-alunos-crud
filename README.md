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

## Desenvolvimento com Docker e Codespaces

O ambiente reproduzível do projeto usa PHP 8.2 + Apache e MariaDB 10.11. Apache/PHP executam como `www-data` na porta interna não privilegiada 8080; para iniciar localmente, copie `.env.example` para `.env`, troque as senhas pelos valores locais descartáveis e execute `docker compose up --build -d`. No Codespaces, `.devcontainer/devcontainer.json` prepara o mesmo Compose e encaminha a porta host 8080 como privada. O banco fica em volume nomeado e não tem porta publicada. O terminal do container `web` não recebe Docker CLI/socket automaticamente; comandos de administração Compose e scripts Docker exigem um host com acesso ao daemon. Git é instalado na imagem após rebuild; o terminal Codespaces permanece root para preservar o acesso ao Codex CLI instalado sob `/root`.

Em schema novo, execute explicitamente `bash scripts/docker-install-clean.sh` no host com acesso ao Compose que controla a instância. O instalador recusa bancos que não estejam vazios, aplica as migrations da instalação limpa, inicializa/verifica a auditoria e não provisiona administrador. Migration 006 é validada à parte para cenários com e sem legado; migration 016 continua fora da instalação principal até análise de duplicidades e collation.

Guias: [Docker Compose](docs/guia-docker.md), [Codespaces](docs/guia-codespaces.md), [instalação limpa](docs/instalacao-limpa-docker.md), [testes isolados](docs/testes-docker.md) e [backup/restauração](docs/backup-restauracao-docker.md). Os relatórios anteriores da VM Muse permanecem como evidência histórica separada.

Validação manual deste ambiente em 15/12/2026: build, healthchecks, PDO, HTTP local, instalação limpa, migrations 006 em ambos os cenários, migration 016 em teste isolado, Foundation/HTTP, Blocos 03–05 e backup/restauração passaram no container. O teste Apache de proteção do webroot passou. A suíte PHP pura apontou uma falha existente no teste de senha Unicode: PCRE 10.40 conta 12 emojis `🔐` como um grafema em `preg_match_all('/\X/u', ...)`, enquanto o teste espera 12; não foi alterada a política de senha nesta implementação. Playwright completo continua na CI.

Na auditoria Codespaces de 15/12/2026, a fixture do teste de senha foi ajustada para 12 grafemas com marca combinante, evitando depender da segmentação de emojis consecutivos desta versão do PCRE. A política de senha permaneceu inalterada.

## Validação automatizada de release — estado integrado em 12/12/2026

A branch `main` inclui o workflow manual/consolidado de release em `.github/workflows/release-validation.yml`. Ele encadeia Foundation e Playwright (Chromium, Firefox e WebKit) e publica um resumo PASS/FAIL. Também é possível executar a Foundation manualmente pela aba Actions.

Evidências pós-merge da base atual (`002f72bdaaecbba34bb3c3c75154b7713c1b43b6`, PR #54 documental):
- Foundation: [run #49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499) — 14/14 jobs aprovados.
- Playwright: [run #49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488) — Chromium, Firefox e WebKit aprovados.
- O job financeiro inclui um smoke test de backup/restauração em bancos descartáveis MySQL 8.0 e MariaDB 10.11, comparando dados/estrutura e verificando a cadeia de auditoria após o restore.

**Limite:** esses testes não configuram backup externo, retenção, alertas, restauração em host separado, HTTPS/proxy real nem aceite operacional de banco persistente. Consulte a seção 44 da matriz de rastreabilidade para o plano de fechamento e as pendências externas.

## Evidências históricas — VM Muse

Os relatórios da VM Muse registram execuções anteriores e permanecem como evidência histórica; não afirmam que o banco ou a VM continuam ativos. **XAMPP no notebook não é requisito.**

Ambiente validado em 06/12/2026:
- Ubuntu 24.04.5 LTS;
- PHP CLI 8.2.36, com PDO/pdo_mysql e extensões necessárias;
- MariaDB 10.11.14;
- Apache 2.4.58.

A instalação limpa foi aprovada em banco descartável `academia_alunos`, com migrations 001–008 e 015, cadeia de auditoria inicializada e inspeção estrutural concluída. A CI pós-merge da PR #25 também terminou com 13/13 jobs aprovados.

**Limites dessa evidência:** não representa o banco pessoal do notebook Windows, não valida MariaDB 10.4.32, não inclui a migration 016, não registra smoke tests manuais dos Blocos 01/02 e não homologa HTTPS/proxy real.

- Procedimento de retomada e diagnóstico: `docs/runbook-homologacao-vm-muse.md`.
- Evidências detalhadas: `docs/relatorio-homologacao-vm-muse-2026-12-06.md`.
- Inspeção HTTP/visual limitada de 09/12: `docs/relatorio-homologacao-http-visual-vm-muse-2026-12-09.md`.
- O runbook XAMPP abaixo fica disponível apenas como alternativa para outro ambiente; não é requisito para esta homologação.

## Alternativa local (XAMPP)

XAMPP continua opcional. As instruções históricas abaixo foram substituídas para novas instalações pelo procedimento Docker/Codespaces documentado acima; não use uma sequência antiga como atualização automática de banco. Para retomar uma homologação específica da VM, consulte o runbook e os relatórios históricos listados na seção anterior. Banco existente ou estado parcial requer inspeção e plano próprio antes de qualquer DDL.

### Cuidados obrigatórios antes de liberar o sistema

- **Nome do banco:** `banco.sql` e as migrations atuais usam explicitamente o schema `academia_alunos` (por meio de `CREATE DATABASE` / `USE academia_alunos`). Mantenha `database` no arquivo local e `DB_NAME` no ambiente exatamente como `academia_alunos`. Alterar apenas a configuração da aplicação para outro nome não redireciona as migrations; uma mudança de nome exige ajuste coordenado dos scripts SQL e da configuração.
- **Banco existente:** não trate a sequência de instalação nova como atualização automática. Antes de importar qualquer SQL ou executar migrations em banco com dados, faça backup completo e inspecione tabelas, colunas, índices e triggers. Não repita migrations parcialmente executadas.
- **Engine de alunos:** a migration 005 cria chaves estrangeiras que referenciam `alunos`; confirme que essa tabela usa InnoDB antes de aplicá-la. Consulte `SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'alunos';`. Se o mecanismo não for InnoDB, interrompa a instalação e planeje a conversão com backup e janela controlada; não tente contornar removendo as FKs.
- **Perfis herdados:** a migration `007_administrative_roles.sql` atribui `ADMINISTRADOR` às contas que já existiam em `usuarios` quando a coluna é criada. Antes de abrir o sistema a usuários reais, revise individualmente essas contas e reduza os perfis que não devam ser administrativos, usando o fluxo autorizado da aplicação para preservar a auditoria. Em instalação nova, registre que não havia contas preexistentes antes do provisionamento.
- **Prontidão:** para a homologação de referência, use `docs/runbook-homologacao-vm-muse.md` e `docs/relatorio-homologacao-vm-muse-2026-12-06.md`. O runbook XAMPP é uma alternativa opcional, não um requisito. O checklist `docs/pre-merge-checklist-bloco-01-2026-11-24.md` é um registro histórico de integração. CI verde não substitui verificações do ambiente de destino.

> A migration 008 instala triggers que impedem inserções diretas na tabela de auditoria. Depois dela, eventos devem ser escritos pelo serviço transacional da aplicação. Por isso, o marcador histórico precisa ser criado antes de aplicar essa migration.

## Configuração do banco

- Docker/Codespaces: arquivo local ignorado `.env`; XAMPP: `config/database.local.php`.
- CI/ambiente de produção: variáveis `APP_ENV=production`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` e `DB_PASSWORD` obrigatórias.
- Nunca versione credenciais reais. Não exponha o projeto ou dados reais; esta é uma base acadêmica.

### HTTPS e cookie de sessão

- Em XAMPP local sem TLS, não defina `TRUSTED_PROXY_IPS`; o cookie de sessão permanece sem `Secure` para permitir o ambiente HTTP local.
- Em produção, publique a aplicação somente por HTTPS. Se TLS terminar em proxy reverso, configure `TRUSTED_PROXY_IPS` com os IPs exatos dos proxies que se conectam diretamente ao PHP, separados por vírgula.
- O proxy confiável deve sobrescrever `X-Forwarded-Proto` com um único valor (`https` ou `http`), nunca acrescentar o valor recebido do cliente. O PHP só considera esse cabeçalho quando `REMOTE_ADDR` corresponde exatamente a um IP configurado.
- Não use curingas, faixas amplas ou endereços de clientes nessa lista. Restrinja também o acesso direto à origem para que o tráfego passe pela borda confiável.
- Valide o IP real visto em `REMOTE_ADDR` no ambiente de implantação antes de liberar o sistema.


## Testes

**Execute testes de persistência e migrations somente em banco descartável, nunca no banco de desenvolvimento persistente ou em produção.** Use `bash scripts/docker-tests.sh <suite>` para executar no MariaDB temporário em `tmpfs`; consulte [testes isolados](docs/testes-docker.md). Os scripts `tests/prepare-*.sh` são preparadores da CI e não são atualização do banco da aplicação.

A CI valida sintaxe PHP, política de senha, RBAC, configuração de banco, migrations e integridade transacional em MySQL 8.0 e MariaDB 10.11. Os testes do Bloco 03 cobrem migrations 005/006, compatibilidade InnoDB, preservação/reexecução da carga legada, cálculo temporal, catálogo, criação/cancelamento de matrículas, revisão, retificação, rollback e concorrência. A migration 016 (`database/migrations/016_student_email_unique.sql`) também é exercitada em banco descartável: o fluxo valida colisões existentes antes de criar o índice UNIQUE `uq_alunos_email`, sem apagar ou mesclar registros. O teste `tests/migration-block-03.sh` aplica a migration 016 antes das fixtures legadas de 005/006; `tests/prepare-block-03-test-database.sh` prepara o banco descartável dos testes de domínio com as migrations 015 e 016. A integração HTTP cobre autenticação, CSRF, RBAC, CRUD protegido, unicidade do e-mail no cadastro/edição, catálogo, snapshots, cancelamento, revisão legada e revogação de sessões paralelas.

## Escopo futuro e módulos parciais

Frequência e check-in foram integrados à `main` pela PR #31. O Bloco 05 possui a primeira camada financeira integrada: domínio/persistência, tela `financeiro.php`, endpoints HTTP autenticados para registro idempotente de pagamentos e cancelamento de cobranças elegíveis sem pagamentos, com autenticação, RBAC e CSRF. A PR #44 acrescentou testes Playwright que submetem os formulários e conferem os resultados em Chromium, Firefox e WebKit. Na base atual `002f72bdaaecbba34bb3c3c75154b7713c1b43b6`, a Foundation pós-merge [#49044726499](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726499) concluiu com 14/14 jobs aprovados e o Playwright [#49044726488](https://github.com/Alex5762/academia-alunos-crud/actions/runs/49044726488) passou nos três navegadores. A PR #54 atualizou documentação e evidências, sem alterar código funcional.

O módulo financeiro permanece parcial: gateway/checkout, cobrança recorrente, parcelamento automático e estorno/devolução estão fora do escopo integrado acordado. A homologação operacional em banco persistente também está pendente. Grade fixa de aulas e módulos completos adicionais de dashboard/relatórios permanecem fora da linha integrada e dependem de escopo/revisão próprios. Planos e matrículas pertencem ao Bloco 03.

### Rate limit e auditoria de autenticação

O login bloqueia uma combinação de e-mail normalizado e origem após cinco falhas em uma janela de 15 minutos, por mais 15 minutos. A tabela de tentativas guarda hashes SHA-256; falhas de credenciais que passam pelo bloqueio entram na cadeia append-only como `login_falhou`, sem e-mail ou IP. Um login válido limpa o contador. Registros sem atividade por mais de um dia são removidos.
