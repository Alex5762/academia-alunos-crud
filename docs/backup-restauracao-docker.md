# Backup e restauração de desenvolvimento

Dados do Compose são descartáveis e não devem conter informações reais. O volume MariaDB não substitui backup. Não importar dumps da VM Muse neste ambiente.

Para validar o processo sem usar o volume de desenvolvimento:

```sh
FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE=1 bash scripts/docker-tests.sh backup
```

Esse smoke cria o schema completo em container temporário, inicializa/verifica a cadeia, grava um evento de prova pela API de auditoria, produz dump lógico com triggers e restaura em schema separado no mesmo container efêmero. Compara a quantidade de tabelas/evento de prova e verifica a cadeia restaurada; ao terminar, o script remove o schema de restauração e o wrapper remove toda a stack de teste.

Isso valida tecnicamente o dump/restauração no teste local. Não define retenção, cópia externa, criptografia em repouso, transferência segura, restauração em host separado ou procedimento operacional para dados persistentes.
