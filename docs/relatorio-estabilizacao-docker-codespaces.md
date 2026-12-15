# Relatório de estabilização Docker/Codespaces — 15/12/2026

## Estado da execução

Branch publicada: `feat/codespaces-docker`. Base: `37e0fc674b36dbcef9b6711259e7c96c1c5681e7`. Correções Sonar/runtime no commit `1d0daaeea7f54593eff587f3d7e0cabad7b447bd`; reforço do smoke Git para usuários `www-data` e root no commit `a8001fe5d42736e92cb4aeb6a64939b89120637e`. A validação final do código passou nesse snapshot. PR #59 para `main`: https://github.com/Alex5762/academia-alunos-crud/pull/59 — aberta em rascunho, não mesclada. O executável Git está ausente neste terminal; o inventário inicial foi apurado lendo o índice v2 e comparando-o com a árvore do commit-base pela API do GitHub.

Os 25 arquivos históricos da frente estavam staged no índice inicial e seus hashes coincidiam com o workspace; não havia diferenças unstaged nos rastreados naquele inventário. `.env` não constava no índice. As alterações foram publicadas na branch por API GitHub porque o executável Git não está instalado neste container. `.env` foi excluído dos commits e não foi lido.

## Arquitetura e ambiente observados

- `web`: imagem `php:8.2-apache-bookworm`, Apache, `pdo_mysql`, bind mount do repositório e publicação local da porta 8080.
- `database`: MariaDB 10.11, sem porta publicada, na rede Compose privada, com volume nomeado persistente.
- `compose.test.yaml`: banco efêmero em `tmpfs`, rede interna sem porta publicada e runner com código montado somente para leitura.
- O processo de terminal desta sessão é UID 0. A imagem anterior também iniciava root por omitir `USER`; o Dev Container agora declara `remoteUser: root` para as ferramentas remotas, incluindo o Codex.
- O Codex CLI observado está em `/root/.vscode-remote`; `/root` e `extensions` têm modo `700`. O serviço Apache/PHP foi alterado para iniciar como `www-data` (UID 33), enquanto processos VS Code/terminal permanecem root. O build smoke da imagem validou o processo de serviço; o rebuild/reattach no Codespaces real ainda não foi possível nesta sessão.
- Não há Docker CLI nem `/var/run/docker.sock` nesta sessão. Adicionar somente o cliente não habilitaria `docker compose`, `docker inspect` ou execução de scripts que dependem do daemon.
- PHP 8.2, `PDO`, `pdo_mysql` e `mbstring` estão disponíveis nesta sessão.

## Alterações desta estabilização

- `Dockerfile`/`compose.yaml`: a imagem instala Git, declara `/var/www/html` como caminho Git confiável, executa Apache/PHP como `www-data` e usa a porta interna 8080. O Compose encaminha e testa essa porta.
- `.devcontainer/devcontainer.json`: `remoteUser: root` mantém acesso ao Codex injetado sob `/root` sem elevar o processo Apache do container.
- `compose.test.yaml`, `scripts/docker-tests.sh`, `scripts/docker-test-runner.sh`, `tests/database-user-account-administration.php` e `tests/backup-restore-smoke.sh`: credencial do banco efêmero agora é gerada aleatoriamente por execução e propagada com verificação de igualdade; nenhum valor fixo de senha de teste é necessário.
- `tests/docker-runtime-smoke.sh` e `.github/workflows/docker-validation.yml`: novo teste de regressão constrói a imagem, verifica UID 33, Git/status do workspace montado somente para leitura como `www-data` e root, e uma resposta PHP real do Apache.
- `tests/password-policy.php`: fixture Unicode passou a usar grafemas com marca combinante, cuja contagem é estável no PCRE disponível. A política de senha não foi alterada.
- `tests/database-enrollment-authorization-concurrency.php`: fixture da corrida bloqueia somente a linha do ator que será revogado. Diagnóstico InnoDB confirmou `LOCK WAIT`; o teste consulta `innodb_lock_waits` e tem fallback pelo thread ID no monitor InnoDB.
- `scripts/docker-test-runner.sh`: os casos `enrollments.create` e `enrollments.cancel` rodam em processos PHP separados, no mesmo formato usado pela CI geral. A suíte Docker completa passou no HEAD publicado.
- `README.md`, `docs/guia-docker.md` e `docs/guia-codespaces.md`: requisitos Docker esclarecidos. A administração Compose e scripts dependentes do daemon devem rodar no host que controla o Compose; o terminal Codespaces atual não tem CLI/socket.
- `docs/guia-codespaces.md`, `docs/guia-docker.md` e `README.md` descrevem a separação entre serviço não root e terminal root, a porta interna 8080 e o rebuild necessário.

## Banco de dados

O relato do ambiente informa `academia_alunos` vazio e conexão PDO aprovada. Nesta sessão, não foi possível confirmar container, volume, projeto Compose, contagem de tabelas ou descartabilidade: não há Docker CLI/socket. Nenhuma migration, importação ou escrita foi executada. A instalação limpa e todas as validações de estrutura permanecem pendentes até a confirmação do alvo no host Compose apropriado.

## Validações executadas

- **APROVADO:** lint PHP em todos os arquivos PHP do workspace, sem erros de sintaxe.
- **APROVADO:** `database-configuration.php` — 18 verificações; `access-control.php`; `request-security-context.php`; `enrollment-interval.php` — 24 asserções; `enrollment-period-calculator.php` — 30 asserções; `enrollment-status.php` — 20 asserções; `finance-dashboard-status.php`; `finance-money-format.php`; `report-period.php` — 40 asserções.
- **APROVADO:** `password-policy.php` passou depois da troca da fixture de emojis consecutivos por 12 grafemas com marca combinante; a política da aplicação não mudou.
- **APROVADO:** workflow Docker completo no HEAD `df73033` (run 49670158854): pure, installation, migrations 006/016, Foundation, Block 03, Attendance, Finance, suíte geral, backup/restauração e duas execuções de webroot passaram.
- **APROVADO:** Playwright E2E nos três navegadores (run 49670158843) e Release Validation (run 49670159188) passaram.
- **APROVADO:** CI Foundation no rerun (run 49670158853) passou em MySQL 8 e MariaDB 10.11. O primeiro attempt teve falha transitória ao buscar pacote Microsoft (HTTP 403) no job MariaDB de Finance; a reexecução isolada desse job passou.
- **APROVADO:** testes PHP puros após a correção: configuration (18), password policy, access control, request security context, enrollment interval (24), period calculator (30), status (20), finance status/format e report period (40).
- **APROVADO:** `bash -n` nos scripts Docker/backup e lint PHP do teste de administração de contas; JSON do Dev Container válido.
- **APROVADO:** workflow Docker no snapshot `a8001fe` (run 49677328531): build smoke da imagem, UID 33, `git --version`, `git status` em workspace montado somente para leitura como `www-data` e root, resposta PHP por Apache, configuração Compose, suites pure/installation/006/016/Foundation/Block 03/Attendance/Finance/all/backup e webroot duas vezes.
- **APROVADO:** CI Foundation (run 49677328661), Playwright Chromium/Firefox/WebKit (run 49677328608) e Release Validation (run 49677328640) passaram no snapshot `a8001fe`.
- **PENDENTE:** o rebuild/reopen do Codespaces real, validação do terminal root com o Codex CLI pós-rebuild e verificação da branch/índice nesse Codespace exigem acesso à ação de rebuild do Codespaces, indisponível neste terminal.
- **APROVADO:** nova análise SonarCloud da PR após as correções: Security Rating A (`new_security_rating=1.0`), `new_vulnerabilities=0`, `security_hotspots=0`, 100% dos hotspots revisados e Quality Gate `OK`.

## Segurança e pendências

### Análise SonarCloud da PR #59

Análise anterior `3f071d4a-0cf3-4a2b-968b-acc090f5c9cd` encontrou Security Rating **E** e Quality Gate failed. O endpoint público `api/issues/search` retornou três vulnerabilidades abertas no código novo; `api/hotspots/search` retornou zero hotspots. Não foi necessário marcar issue ou hotspot como Safe, False Positive ou Fixed. Após as correções, a consulta da análise da PR retornou zero vulnerabilities, zero hotspots, Security Rating **A** (`1.0`) e Quality Gate **OK**. Não foi usada autenticação Sonar nesta consulta pública de leitura.

| Regra | Severidade / tipo | Local e trecho | Risco e correção aplicada |
|---|---|---|---|
| `yaml:S2068` | MAJOR / vulnerability | `.github/workflows/docker-validation.yml`, bloco Validate Compose configurations (linha 52 no snapshot analisado), atribuições de variáveis de senha | Valores literais de credenciais em YAML podem ser copiados/reutilizados e confundem o scanner. O workflow agora gera uma senha aleatória efêmera em runtime, passa-a ao Compose sem imprimi-la e remove a variável ao fim do passo. |
| `secrets:S7538` | BLOCKER / vulnerability | `.github/workflows/docker-validation.yml:55`, valor root MariaDB de teste | O scanner tratou o literal como senha MariaDB que precisa ser revogada/rotacionada. Era um valor exclusivo de validação, sem acesso a dados externos; ainda assim removido do código e substituído por material aleatório novo a cada execução. Credenciais fixas de teste em `compose.test.yaml` e guardas relacionadas também foram eliminadas. |
| `docker:S6471` | MINOR / vulnerability | `Dockerfile:1`, imagem `php:8.2-apache-bookworm` com usuário padrão root | O serviço web teria UID 0, ampliando o impacto de comprometimento. A imagem agora configura Apache na porta 8080 e finaliza com `USER www-data`; o Dev Container usa `remoteUser: root` somente para terminal/VS Code e acesso ao Codex. Smoke test verifica UID, Git e execução PHP no Apache. |

O texto observado de cada finding foi o do endpoint Sonar: literal de `PASSWORD`, instrução de remover/rotacionar a senha MariaDB e imagem PHP com root default. Não houve fluxo adicional reportado (`flows: []`); os contextos completos do workflow, compose e inicialização Apache foram inspecionados. Os findings sumiram da análise posterior depois da alteração do código; não foram resolvidos manualmente nem excluídos da análise.

- O volume MariaDB persistente não foi removido nem modificado.
- `.env` não foi lido, staged ou incluído no relatório.
- Migration 016 permanece fora da instalação principal.
- O Docker CLI não foi adicionado ao container por ausência de socket confirmado; não foi configurado Docker-in-Docker.
- Antes de instalar o schema persistente, confirmar no host Compose o projeto, serviço MariaDB, volume associado, ausência de tabelas e caráter descartável do destino. Nenhuma instalação foi executada nesta etapa.
- Docker CLI, daemon e socket continuam ausentes no container desta auditoria; administração Compose permanece no host. O smoke test de CI valida a imagem sem pretender provar disponibilidade do daemon no Codespaces conectado.
- Branch e PR foram publicadas e continuam em draft. Não houve merge. O teste Docker de CI confirma Git/status e Apache rootless na imagem construída; a etapa de rebuild dentro do Codespaces continua pendente porque o ambiente atual não oferece controle de rebuild, Docker CLI ou socket.
