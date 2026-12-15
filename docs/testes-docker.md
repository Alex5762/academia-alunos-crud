# Testes Docker isolados

Use `bash scripts/docker-tests.sh <suite>`. Cada chamada cria um projeto Compose com MariaDB 10.11 em `tmpfs`, sem porta publicada, rede interna e senha aleatória gerada só para a execução; ao sair, remove containers e volumes. O runner verifica a senha recebida e recusa host/schema/configuração diferente. A stack de teste não monta o volume de desenvolvimento.

Suites disponíveis:

| Suite | Conteúdo |
|---|---|
| `tests/docker-runtime-smoke.sh` (CI) | Build da imagem, UID não privilegiado, Git/status do workspace e execução PHP via Apache em porta interna 8080 |
| `pure` | Testes PHP sem banco e regras de domínio puras |
| `installation` | Instalação limpa completa (006 e 016 omitidas), conexão PDO e cadeia de auditoria |
| `migration-006` | Cenário sem alunos legados e cenário com fixtures legadas, em schemas resetados separados |
| `migration-016` | Teste próprio da migration 016 com duplicidade case-insensitive e sem duplicidade |
| `foundation` | Banco, auditoria, rate limit, administração e HTTP da Foundation |
| `block-03` | Preparação de domínio e testes de matrícula/revisão/concorrência |
| `attendance` | Banco, concorrência e HTTP de frequência |
| `finance` | Banco e HTTP financeiro |
| `backup` | Backup lógico e restauração em schema temporário dentro da stack descartável; exige `FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE=1` |
| `all` | Suites anteriores em sequência; não inclui backup, que exige autorização explícita |

Exemplos:

```sh
bash scripts/docker-tests.sh pure
bash scripts/docker-tests.sh installation
bash scripts/docker-tests.sh migration-006
bash scripts/docker-tests.sh migration-016
FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE=1 bash scripts/docker-tests.sh backup
```

Cada suite de banco é uma execução separada e descartável. Não execute diretamente `tests/prepare-*.sh`, migrations de teste ou scripts de integração contra o serviço de desenvolvimento. A suíte `webroot-protection.sh` usa um container Apache dedicado; verifique antes se a porta 18081 e nome de container não estão ocupados. A CI permanece responsável por Playwright em Chromium, Firefox e WebKit.

`all` executa todas as suítes listadas exceto `backup` e retorna código diferente de zero se alguma falhar; continua as demais para reunir resultados.

Uma falha de suite não autoriza repetir migrations sobre o banco persistente. Reexecute a suite isolada; o runner cria banco novo.
