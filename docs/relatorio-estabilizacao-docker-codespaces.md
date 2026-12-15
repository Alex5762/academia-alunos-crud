# Relatório de estabilização Docker/Codespaces — 15/12/2026

## Estado da execução

Esta sessão está em `feat/codespaces-docker`, com `HEAD` local em `37e0fc674b36dbcef9b6711259e7c96c1c5681e7` (o mesmo commit registrado para `main` no clone). A ref remota `feat/codespaces-docker` não foi encontrada na pesquisa GitHub. O executável Git não está instalado neste container, então o estado foi apurado lendo o índice v2 e comparando-o com a árvore do commit-base pela API do GitHub.

Os 25 arquivos históricos da frente estão staged no índice; os hashes dos arquivos no workspace coincidem com os do índice. `.env` não consta no índice. O relatório não inclui nenhum valor de `.env`. Não havia diferenças unstaged nos arquivos rastreados quando a inspeção foi feita. A branch ainda não possui commit próprio neste clone.

## Arquitetura e ambiente observados

- `web`: imagem `php:8.2-apache-bookworm`, Apache, `pdo_mysql`, bind mount do repositório e publicação local da porta 8080.
- `database`: MariaDB 10.11, sem porta publicada, na rede Compose privada, com volume nomeado persistente.
- `compose.test.yaml`: banco efêmero em `tmpfs`, rede interna sem porta publicada e runner com código montado somente para leitura.
- O processo de terminal desta sessão é UID 0. A imagem PHP mantém root como usuário padrão e o Dev Container não declara `remoteUser`.
- O Codex CLI desta sessão está dentro de `/root/.vscode-remote`; `/root` e `extensions` têm modo `700`. Mudar o terminal para UID 1000 sem confirmar outra instalação/injeção do CLI o tornaria inacessível.
- Não há Docker CLI nem `/var/run/docker.sock` nesta sessão. Adicionar somente o cliente não habilitaria `docker compose`, `docker inspect` ou execução de scripts que dependem do daemon.
- PHP 8.2, `PDO`, `pdo_mysql` e `mbstring` estão disponíveis nesta sessão.

## Alterações desta estabilização

- `Dockerfile`: Git adicionado à lista de pacotes da imagem, para disponibilizá-lo de forma reproduzível após rebuild.
- `tests/password-policy.php`: fixture Unicode passou a usar grafemas com marca combinante, cuja contagem é estável no PCRE disponível. A política de senha não foi alterada.
- `tests/database-enrollment-authorization-concurrency.php`: fixture da corrida agora bloqueia somente a linha do ator que será revogado, em vez de bloquear uma varredura de todas as contas. A primeira validação GitHub repetiu timeout nesse caso de cancelamento; a nova fixture ainda precisa de CI verde.
- `scripts/docker-test-runner.sh`: os casos de autorização `enrollments.create` e `enrollments.cancel` agora rodam em processos PHP separados, no mesmo formato usado pela CI geral. O timeout ainda precisa de confirmação no workflow Docker completo.
- `tests/database-enrollment-authorization-concurrency.php`: o diagnóstico InnoDB confirmou que o worker estava em `LOCK WAIT`, mas a consulta por thread em `information_schema.innodb_trx` não o identificou no runner MariaDB. O teste agora usa `innodb_lock_waits` e, como fallback, associa a transação ao thread ID no monitor InnoDB. Aguarda nova execução Docker.
- `README.md`, `docs/guia-docker.md` e `docs/guia-codespaces.md`: requisitos Docker esclarecidos. A administração Compose e scripts dependentes do daemon devem rodar no host que controla o Compose; o terminal Codespaces atual não tem CLI/socket.
- A configuração de usuário remoto foi mantida sem alteração nesta etapa porque a localização/permissões atuais do Codex CLI não permitem validar com segurança uma troca para UID 1000. O terminal continua root como limitação conhecida.

## Banco de dados

O relato do ambiente informa `academia_alunos` vazio e conexão PDO aprovada. Nesta sessão, não foi possível confirmar container, volume, projeto Compose, contagem de tabelas ou descartabilidade: não há Docker CLI/socket. Nenhuma migration, importação ou escrita foi executada. A instalação limpa e todas as validações de estrutura permanecem pendentes até a confirmação do alvo no host Compose apropriado.

## Validações executadas

- **APROVADO:** lint PHP em todos os arquivos PHP do workspace, sem erros de sintaxe.
- **APROVADO:** `database-configuration.php` — 18 verificações; `access-control.php`; `request-security-context.php`; `enrollment-interval.php` — 24 asserções; `enrollment-period-calculator.php` — 30 asserções; `enrollment-status.php` — 20 asserções; `finance-dashboard-status.php`; `finance-money-format.php`; `report-period.php` — 40 asserções.
- **PARCIAL:** na primeira execução, `password-policy.php` falhou porque o PCRE 10.40 disponível conta a sequência de emojis do fixture como um grafema. O fixture foi corrigido sem alterar a política; a reexecução ainda está pendente neste relatório.
- **APROVADO:** no primeiro workflow Docker, suites pure, installation, migrations 006/016 e Foundation passaram. A execução parou em Block 03 por timeout em `database-enrollment-authorization-concurrency.php` (`enrollments.cancel`). O rerun reproduziu o mesmo timeout; suites posteriores ficaram skipped.
- **APROVADO:** GitHub Playwright E2E passou em Chromium, Firefox e WebKit. Foundation/CI passou após reexecução; Release Validation passou. Os jobs MySQL 8 e MariaDB concluídos passaram, exceto o teste de autorização concorrente de matrículas em MySQL, reexecutado para diagnóstico.
- **PENDENTE:** Block 03 após o ajuste da fixture, Attendance, Finance, backup/restauração e ambas as execuções de proteção do webroot ainda precisam de uma execução completa do workflow Docker.
- **PENDENTE:** instalação do banco persistente, rebuild, Git dentro da imagem, usuário não privilegiado e Codex após rebuild: ainda sem evidência local.

## Segurança e pendências

- O volume MariaDB persistente não foi removido nem modificado.
- `.env` não foi lido, staged ou incluído no relatório.
- Migration 016 permanece fora da instalação principal.
- O Docker CLI não foi adicionado ao container por ausência de socket confirmado; não foi configurado Docker-in-Docker.
- Antes de instalar o schema, confirmar no host Compose o projeto, serviço MariaDB, volume associado, ausência de tabelas e caráter descartável do destino.
- Para concluir a publicação, restaurar Git no ambiente de trabalho (ou reconstruir a imagem com Git), verificar novamente o diff, criar a branch remota a partir do commit-base, publicar apenas os arquivos revisados e aguardar o workflow real. Nenhum commit, push, PR ou merge foi realizado nesta etapa.
