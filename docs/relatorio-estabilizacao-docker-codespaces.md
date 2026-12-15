# Relatório de estabilização Docker/Codespaces — 15/12/2026

## Estado da execução

Branch publicada: `feat/codespaces-docker`. Base: `37e0fc674b36dbcef9b6711259e7c96c1c5681e7`. O snapshot de implementação validado é `df73033f4e13f89f58aa27e30b3249c6f19e58cb`; commits documentais posteriores também passaram os workflows. PR #59 para `main`: https://github.com/Alex5762/academia-alunos-crud/pull/59 — aberta em rascunho, não mesclada. O executável Git está ausente neste container; a situação local foi inicialmente apurada lendo o índice v2 e comparando-o com a árvore do commit-base pela API do GitHub.

Os 25 arquivos históricos da frente estavam staged no índice inicial e seus hashes coincidiam com o workspace; não havia diferenças unstaged nos rastreados naquele inventário. `.env` não constava no índice. As alterações foram publicadas na branch por API GitHub porque o executável Git não está instalado neste container. `.env` foi excluído dos commits e não foi lido.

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
- `tests/database-enrollment-authorization-concurrency.php`: fixture da corrida bloqueia somente a linha do ator que será revogado. Diagnóstico InnoDB confirmou `LOCK WAIT`; o teste consulta `innodb_lock_waits` e tem fallback pelo thread ID no monitor InnoDB.
- `scripts/docker-test-runner.sh`: os casos `enrollments.create` e `enrollments.cancel` rodam em processos PHP separados, no mesmo formato usado pela CI geral. A suíte Docker completa passou no HEAD publicado.
- `README.md`, `docs/guia-docker.md` e `docs/guia-codespaces.md`: requisitos Docker esclarecidos. A administração Compose e scripts dependentes do daemon devem rodar no host que controla o Compose; o terminal Codespaces atual não tem CLI/socket.
- A configuração de usuário remoto foi mantida sem alteração nesta etapa porque a localização/permissões atuais do Codex CLI não permitem validar com segurança uma troca para UID 1000. O terminal continua root como limitação conhecida.

## Banco de dados

O relato do ambiente informa `academia_alunos` vazio e conexão PDO aprovada. Nesta sessão, não foi possível confirmar container, volume, projeto Compose, contagem de tabelas ou descartabilidade: não há Docker CLI/socket. Nenhuma migration, importação ou escrita foi executada. A instalação limpa e todas as validações de estrutura permanecem pendentes até a confirmação do alvo no host Compose apropriado.

## Validações executadas

- **APROVADO:** lint PHP em todos os arquivos PHP do workspace, sem erros de sintaxe.
- **APROVADO:** `database-configuration.php` — 18 verificações; `access-control.php`; `request-security-context.php`; `enrollment-interval.php` — 24 asserções; `enrollment-period-calculator.php` — 30 asserções; `enrollment-status.php` — 20 asserções; `finance-dashboard-status.php`; `finance-money-format.php`; `report-period.php` — 40 asserções.
- **APROVADO:** `password-policy.php` passou depois da troca da fixture de emojis consecutivos por 12 grafemas com marca combinante; a política da aplicação não mudou.
- **APROVADO:** workflow Docker completo no HEAD `df73033` (run 49670158854): pure, installation, migrations 006/016, Foundation, Block 03, Attendance, Finance, suíte geral, backup/restauração e duas execuções de webroot passaram.
- **APROVADO:** Playwright E2E nos três navegadores (run 49670158843) e Release Validation (run 49670159188) passaram.
- **APROVADO:** CI Foundation no rerun (run 49670158853) passou em MySQL 8 e MariaDB 10.11. O primeiro attempt teve falha transitória ao buscar pacote Microsoft (HTTP 403) no job MariaDB de Finance; a reexecução isolada desse job passou.
- **PENDENTE:** SonarCloud publicou comentário automático para a PR indicando Quality Gate failed por `E Security Rating on New Code` (requisito A). Os detalhes de issues/hotspots não ficaram acessíveis nesta sessão; revisão desse alerta ainda é necessária.
- **PENDENTE:** instalação do banco persistente, rebuild, Git dentro da imagem, usuário não privilegiado e Codex após rebuild: ainda sem evidência local.

## Segurança e pendências

- O volume MariaDB persistente não foi removido nem modificado.
- `.env` não foi lido, staged ou incluído no relatório.
- Migration 016 permanece fora da instalação principal.
- O Docker CLI não foi adicionado ao container por ausência de socket confirmado; não foi configurado Docker-in-Docker.
- Antes de instalar o schema persistente, confirmar no host Compose o projeto, serviço MariaDB, volume associado, ausência de tabelas e caráter descartável do destino. Nenhuma instalação foi executada nesta etapa.
- Docker CLI, daemon e socket continuam ausentes no container Codespaces; administração Compose permanece no host.
- Branch e PR foram publicadas. Não houve merge. Rebuild e confirmação local do Git na imagem ainda estão pendentes.
