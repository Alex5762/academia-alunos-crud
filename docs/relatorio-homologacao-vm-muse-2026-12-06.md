# Homologação de referência na VM Muse — FitControl

**Data do diagnóstico:** 2026-12-06 (America/Sao_Paulo)  
**Repositório:** Alex5762/academia-alunos-crud  
**HEAD avaliado originalmente na VM:** 42e9e94145be30ca17798bc0a92c461a10e9e6ce  
**HEAD integrado atual (`main`, após PR #27):** 3438d21f4aeb628b70a79bb411ae1aa50c110e28  
**Ambiente de referência:** VM Muse, Ubuntu 24.04.5 LTS  
**Tipo de banco:** descartável, exclusivo da VM

> Este relatório registra evidências fornecidas na execução da VM. Ele não afirma que o banco XAMPP/Windows do responsável foi inspecionado ou alterado. A VM Muse passa a ser o ambiente de referência desta homologação; instalar XAMPP no notebook não é pré-requisito.

## 1. Resultado executivo

**Instalação limpa e diagnóstico somente leitura aprovados na VM Muse.**

A sequência autorizada foi executada em um banco descartável academia_alunos, com dados fictícios: schema base, migrations 001–008 e 015, marcador histórico, inicialização/verificação da cadeia de auditoria e inspeção dos objetos criados.

Nenhum erro SQL permaneceu ao final. Uma tentativa inicial de inserir os fixtures sem selecionar o banco retornou ERROR 1046: No database selected; o comando foi corrigido incluindo o banco explícito e os dois registros fictícios foram inseridos com sucesso. Nenhuma migration foi repetida por causa desse incidente.

### O que ficou comprovado

- PHP 8.2.36, MariaDB 10.11.14 e Apache 2.4.58 funcionaram juntos na VM Ubuntu 24.04.5.
- O schema academia_alunos foi criado e a aplicação conectou por PDO/TCP com usuário dedicado.
- Migrations 001–008 e 015 foram aplicadas uma única vez, na ordem documentada.
- As estruturas, constraints, FKs e triggers esperadas foram encontradas.
- A carga 006 criou duas revisões PENDENTE_REVISAO, sem inventar matrículas, preços ou vigências.
- A cadeia de auditoria foi inicializada, verificada e reexecutada sem duplicar o marco.
- A inspeção do banco foi realizada somente por consultas de leitura após a instalação.

### O que não ficou comprovado

- O estado do banco real do XAMPP/Windows continua desconhecido e não foi tocado.
- A VM não reproduz o MariaDB 10.4.32 anteriormente identificado no XAMPP; ela utiliza MariaDB 10.11.14.
- A migration 016 não foi aplicada nem avaliada neste ciclo.
- Não foram realizados smoke tests manuais dos Blocos 01/02.
- Nenhum script da pasta tests/ foi executado durante esse diagnóstico.
- Não houve homologação HTTPS/proxy real.

## 2. Ambiente verificado

| Componente | Versão/estado | Evidência relatada |
|---|---|---|
| Sistema operacional | Ubuntu 24.04.5 LTS | /etc/os-release |
| PHP CLI | 8.2.36 | php8.2 -v |
| Extensões PHP | PDO, pdo_mysql, mysqli, mysqlnd, mbstring, curl, xml, zip, sodium, openssl e opcache | php8.2 -m |
| Banco | MariaDB 10.11.14 | SELECT VERSION() |
| Apache | 2.4.58 | curl http://127.0.0.1/ → HTTP 200 |
| Usuário de execução | root na VM | ambiente da VM |

Apache e MariaDB foram iniciados manualmente porque policy-rc.d bloqueou o start automático dos serviços. O Apache respondeu HTTP 200 em 127.0.0.1.

A instalação do PHP foi feita pelo repositório Sury. O método HTTP do apt falhou repetidamente através do proxy de saída; o índice e os pacotes foram baixados com curl e instalados pelo apt a partir do cache. A chave do repositório foi validada com gpgv; o keyring precisou de permissão de leitura para o usuário _apt.

Esses detalhes são observações de provisionamento desta VM, não defeitos do FitControl.

## 3. Código e arquivos utilizados

- HEAD da main: 42e9e94145be30ca17798bc0a92c461a10e9e6ce.
- O clone raso via HTTPS travou através do proxy; foi usado o tarball oficial do branch main via codeload.
- Árvore extraída em ~/workspace/fitcontrol-vm/.
- O runbook extraído foi comparado com o conteúdo da API do GitHub e considerado idêntico, exceto por uma linha em branco final decorrente da extração.
- config/database.local.php foi criado localmente a partir do exemplo e está coberto pelo .gitignore.
- A verificação final de arquivos modificados encontrou somente config/database.local.php, ignorado pelo Git.
- Nenhum código do repositório foi alterado; não houve commit, push ou merge durante a execução na VM.

A VM é volátil: em reinícios anteriores do sandbox, serviços, pacotes, datadir do MariaDB e diretórios de trabalho desapareceram. Antes de retomar qualquer sessão, confirme que o ambiente e o banco descartável ainda existem; não presuma persistência entre reinícios.

## 4. Instalação limpa executada

O banco descartável usado foi academia_alunos. O usuário de banco dedicado foi fitcontrol@127.0.0.1; a autenticação TCP foi confirmada com SELECT CURRENT_USER(). A senha permanece somente no arquivo local ignorado pelo Git e não é registrada neste documento.

| Etapa | Resultado | Evidência |
|---|---|---|
| Criar usuário de banco dedicado e testar TCP | Aprovado | CURRENT_USER() = fitcontrol@127.0.0.1 |
| Criar config/database.local.php | Aprovado | php -l sem erro; arquivo ignorado pelo Git |
| Criar schema academia_alunos | Aprovado | utf8mb4 / utf8mb4_unicode_ci |
| Importar banco.sql | Aprovado | tabela alunos criada; InnoDB efetivo |
| Aplicar migrations 001–005 | Aprovado | todas uma vez e em ordem |
| Inserir dois alunos fictícios antes da 006 | Aprovado | endereços .example.test, sem dados pessoais reais |
| Aplicar migrations 006 e 007 | Aprovado | duas revisões PENDENTE_REVISAO; corte ultimo_aluno_id = 2 |
| Inserir marcador histórico pré-008 | Aprovado | evento auditoria.id = 1 confirmado antes da 008 |
| Aplicar migration 008 | Aprovado | tabelas de integridade e oito triggers |
| Preflight e migration 015 | Aprovado | status inválidos = 0; CHECK criado |
| Executar scripts/inicializar-integridade-auditoria.php | Aprovado | marco criado até evento #1; integridade confirmada |
| Reexecutar inicializador da auditoria | Aprovado | marco já inicializado; nenhuma alteração; integridade confirmada |

A migration 016 não foi aplicada.

### Permissões do usuário descartável

O usuário fitcontrol@127.0.0.1 recebeu privilégios sobre o schema descartável e privilégio global CREATE ON *.* durante a preparação. Isso foi feito apenas nessa VM descartável para permitir a criação do schema. **Não reproduza essa concessão global em produção.** Um ambiente permanente deve separar privilégios administrativos de criação/migration dos privilégios mínimos da conta de execução da aplicação.

## 5. Estado final do banco descartável

### 5.1 Identidade

| Campo | Valor |
|---|---|
| Banco selecionado | academia_alunos |
| Servidor | 10.11.14-MariaDB-0ubuntu0.24.04.1 |
| Produto | Ubuntu 24.04 |
| Engine da tabela alunos | InnoDB |

### 5.2 Tabelas e linhas

| Tabela | Engine | Linhas ao final |
|---|---|---:|
| alunos | InnoDB | 2 |
| auditoria | InnoDB | 1 |
| auditoria_integridade_estado | InnoDB | 1 |
| auditoria_integridade_eventos | InnoDB | 0 |
| controle_importacao_legado | InnoDB | 1 |
| login_tentativas | InnoDB | 0 |
| matriculas | InnoDB | 0 |
| planos | InnoDB | 0 |
| revisoes_legado | InnoDB | 2 |
| revisoes_legado_eventos | InnoDB | 0 |
| usuarios | InnoDB | 0 |
| usuarios_perfis_eventos | InnoDB | 0 |

**Totais:** 12 tabelas, todas InnoDB; 93 colunas; 51 entradas de índice; 10 FKs; 1 CHECK; 8 triggers.

### 5.3 Objetos relevantes verificados

| Migration | Evidência | Resultado |
|---|---|---|
| 001 | usuarios, auditoria, uq_usuarios_email | Presente |
| 002 | usuarios.deve_trocar_senha | Presente, default 1 |
| 003 | login_tentativas, índice único email/origem | Presente |
| 004 | alunos.ativo, idx_alunos_ativo_nome | Presente |
| 005 | cinco tabelas do catálogo/matrículas/revisão e FKs | Presente |
| 006 | controle de corte id=1 e duas revisões pendentes | Presente |
| 007 | usuarios.perfil, índice e usuarios_perfis_eventos | Presente |
| 008 | duas tabelas de integridade e oito triggers | Presente |
| 015 | CHECK chk_alunos_ativo_boolean | Presente |
| 016 | UNIQUE uq_alunos_email | Fora do escopo; não aplicada |

Preflight da migration 015: SELECT COUNT(*) FROM alunos WHERE ativo NOT IN (0,1) retornou **0**.

Estado da cadeia de auditoria: baseline_ultimo_id = 1, baseline_inicializado = 1, ultimo_evento_id = 1; o hash do marco e o último hash coincidiram. A tabela auditoria contém o marcador histórico. As duas revisões legadas permanecem PENDENTE_REVISAO; nenhuma matrícula foi inventada.

## 6. Limitações e decisões preservadas

1. **Banco real do XAMPP:** não foi acessado. Nenhum dado, arquivo ou serviço do notebook Windows foi alterado.
2. **MariaDB 10.4.32:** a versão anteriormente identificada no XAMPP é inferior à versão de referência validada aqui. Este relatório não afirma compatibilidade com MariaDB 10.4.32.
3. **Migration 016:** não aplicada e fora do escopo deste ciclo.
4. **Duplicidade de e-mails:** a consulta de duplicidades não foi executada e não deve ser repetida neste ciclo.
5. **Smoke tests manuais dos Blocos 01/02:** não foram executados e permanecem excluídos deste ciclo.
6. **Scripts da pasta tests/:** nenhum foi executado durante este diagnóstico.
7. **HTTPS/proxy:** não foi homologado em infraestrutura real.
8. **Engine no schema base:** após o diagnóstico original, a PR #27 declarou `ENGINE=InnoDB` em `banco.sql` e adicionou asserção no teste de migração antes das migrations dependentes de FKs. A alteração foi integrada no commit `3438d21f4aeb628b70a79bb411ae1aa50c110e28`; a CI confirmou em MySQL 8.0 e MariaDB 10.11. A alteração não converte tabelas já existentes.
9. **Migration 005:** é DDL sem transação; uma falha parcial exigiria parar e avaliar a recuperação. Não houve falha nessa instalação.
10. **Migration 008:** não é reexecutável; o marcador anterior à instalação dos triggers foi inserido na ordem correta.

## 7. Estado da CI pós-merge

Após o merge da PR #25, a main permaneceu em 42e9e94145be30ca17798bc0a92c461a10e9e6ce.

- CI Foundation: run [#47713649496](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47713649496), 12/12 jobs aprovados.
- Playwright E2E: run [#47713649530](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47713649530), aprovado em Chromium, Firefox e WebKit.
- Total pós-merge: **13/13 jobs aprovados**, sem falhas ou pendências.

A CI é uma evidência separada da instalação limpa na VM; nenhuma das duas comprova o estado do banco Windows/XAMPP.

## 8. Procedimento de retomada na VM Muse

Como o sandbox é volátil, antes de continuar:

1. Confirmar que a VM está ativa e que PHP, MariaDB e Apache ainda existem e estão em execução.
2. Confirmar o HEAD do repositório com git rev-parse HEAD ou consultar a API do GitHub; a referência deste relatório é 42e9e94145be30ca17798bc0a92c461a10e9e6ce.
3. Confirmar se ~/workspace/fitcontrol-vm/ e o banco descartável ainda existem.
4. Confirmar se config/database.local.php existe e continua ignorado pelo Git; nunca exibir seu conteúdo nem a senha.
5. Se a VM reiniciou e perdeu o datadir, não presumir que o banco persistiu. Recriar o ambiente descartável somente com autorização explícita e repetir apenas os passos necessários, não migrations sobre um estado desconhecido.
6. Preservar os resultados deste relatório como evidência histórica, mesmo quando o sandbox desaparecer.

Não executar como parte desta retomada:
- migration 016;
- consulta de duplicidades de e-mail;
- smoke tests manuais dos Blocos 01/02;
- scripts da pasta tests/.

Qualquer ampliação desses limites exige decisão explícita separada.

## 9. Próximas validações possíveis

- Planejar smoke tests permitidos em ambiente descartável, respeitando as exclusões da seção 6.
- Se necessário, preparar homologação HTTPS em ambiente com proxy real, sem inventar IPs ou valores de infraestrutura.

**Conclusão:** o FitControl possui evidência de instalação limpa e inspeção estrutural em uma VM Muse com PHP 8.2.36 e MariaDB 10.11.14, além da CI pós-merge aprovada. O banco real do notebook não foi acessado; a instalação Windows/XAMPP não é requisito para continuar usando a VM como ambiente de homologação.


## 10. Atualização posterior — PR #27 (07/12/2026)

A melhoria de engine que estava listada como possibilidade na seção 9 foi concluída depois do diagnóstico da VM:

- PR [#27](https://github.com/Alex5762/academia-alunos-crud/pull/27) foi integrada.
- Merge commit e HEAD atual da `main`: `3438d21f4aeb628b70a79bb411ae1aa50c110e28`.
- `banco.sql` declara explicitamente `ENGINE=InnoDB` para a tabela base `alunos`.
- `tests/migration-block-03.sh` verifica a engine após importar o schema base e antes das migrations que dependem de FKs.
- A CI validou a mudança em MySQL 8.0 e MariaDB 10.11; PR e validação pós-merge concluíram com **14/14 checks aprovados**, incluindo Playwright E2E e SonarCloud.

Esta atualização não altera os fatos históricos da instalação da VM nem amplia o escopo executado nela. A engine explícita é garantida em novas criações; tabelas existentes não são convertidas automaticamente.
