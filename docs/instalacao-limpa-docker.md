# Instalação limpa no Docker

Este procedimento cobre somente o banco descartável do serviço Compose `fitcontrol`. Não é procedimento de atualização de banco existente.

1. Copie `.env.example` para `.env` e substitua os valores de exemplo por senhas locais descartáveis.
2. Execute `docker compose up --build -d` e espere `database` ficar healthy.
3. Execute `bash scripts/docker-install-clean.sh`. O script verifica container, projeto Compose, imagem MariaDB 10.11, ausência de mapeamento de porta e schema vazio antes de aplicar DDL.
4. Confirme a mensagem de conexão PDO e integridade da cadeia.

A sequência é 001, 002, 003, 004, 005, 007, marcador `evento_legado_baseline`, 008, 015 e 009–013. Migration 006 fica fora desta instalação sem legado; seu comportamento é validado nos dois cenários em banco temporário. Migration 016 permanece fora da instalação principal até análise de duplicidades e collation. Não execute o instalador uma segunda vez: ele recusará schema com tabelas.

Não existe provisioning automático de administrador. O provisionador é CLI-only e cria conta Administrador, portanto use-o apenas se necessário e exclusivamente neste banco descartável. A senha temporária é exibida uma vez e não deve ser registrada em documentação/terminal compartilhado.

Para bancos existentes, incompletos ou com dados, pare: este script não é migração de atualização. Use um runbook específico, backup verificável e revisão do estado real.
