# Bloco 04 — Frequência e check-in

**Estado:** implementação inicial em revisão (PR Draft).  
**Base:** `main` após PR #30.  
**Objetivo:** recuperar o módulo de frequência da PR histórica #1 de forma isolada, preservando a linha de base integrada dos Blocos 01–03.

## Escopo incluído nesta branch

- Migration 009: tabela `checkins`, FKs para aluno/matrícula/usuário, índices de consulta e chave única por aluno/data civil.
- Serviço `AttendanceCheckinService`: elegibilidade de aluno ativo, exatamente uma matrícula vigente, data civil `America/Sao_Paulo`, instante UTC, bloqueio transacional e auditoria SHA-256 na mesma transação.
- Endpoint POST protegido por autenticação, RBAC `attendance.register` e CSRF.
- Página `checkins.php`: indicadores de hoje/mês, registro manual, filtros de período/aluno e histórico limitado a 100 registros.
- CSS isolado em `attendance.css`; o `style.css` existente não é substituído.
- Link condicional para frequência na navegação atual, conforme `attendance.view`.
- Preparação de banco descartável e testes de domínio/persistência em MySQL 8.0 e MariaDB 10.11.
- Teste concorrente com dois processos PHP independentes disputando check-in do mesmo aluno/dia.

## Segurança e integridade

- O horário vem do servidor; o cliente não fornece data/hora de presença.
- A elegibilidade é reavaliada dentro da transação.
- A trava do aluno serializa check-ins concorrentes para o mesmo aluno.
- A chave única no banco é a última barreira contra duplicidade diária.
- O evento `checkin_registrado` e o check-in participam da mesma transação; falha na auditoria deve reverter a presença.
- Não são criados dados ou matrículas reais. A suíte usa somente banco descartável.

## Preparação da suíte

O script `tests/prepare-attendance-test-database.sh` cria um schema limpo e aplica a sequência de migrations 001–008, 015, 016 e 009, incluindo a carga legada e inicialização da cadeia. Ele **não é script de atualização** e não deve ser executado sobre banco persistente.

A migration 016 é aplicada somente no banco descartável para reproduzir a base atual da `main`. Não altera o escopo funcional do Bloco 04.

## Testes automatizados previstos

- Sintaxe PHP do serviço, página e endpoint.
- Migration 009 em MySQL 8.0 e MariaDB 10.11.
- Aluno inativo, sem matrícula, matrícula futura/vencida/cancelada, múltiplas matrículas e aluno inexistente.
- Duplicidade no mesmo dia e novo check-in em dia seguinte.
- Conversão UTC e virada do dia civil local.
- Rollback do check-in se a cadeia de auditoria falhar.
- Integridade final da cadeia de auditoria.
- Concorrência real entre dois processos PHP e duas conexões PDO.

Os resultados só serão considerados aprovados após execução da GitHub Actions no HEAD desta PR. Não usar resultados históricos da PR #1 como evidência para esta branch.

## Pendências antes do aceite

- Revisar o resultado da CI desta PR e corrigir qualquer falha.
- Validar fluxo HTTP completo (login, permissão, CSRF, POST, redirect e histórico) em banco descartável.
- Adicionar cobertura E2E visual nos navegadores, se a infraestrutura atual do projeto permitir sem duplicar workflows.
- Fazer inspeção visual/manual na VM Muse ou ambiente descartável equivalente; XAMPP no notebook não é requisito.
- Não aplicar migration 009 em banco persistente sem backup verificável, inventário de schema/engine/índices e autorização explícita.
- Não mesclar a PR sem aprovação explícita.

## Limites

Este incremento é check-in manual; não inclui leitor biométrico, QR code, catraca, geolocalização, controle de acesso físico ou sincronização offline. A integração do Bloco 04 nesta PR não declara os Blocos 05–07 integrados. A PR histórica #1 permanece sem merge.
