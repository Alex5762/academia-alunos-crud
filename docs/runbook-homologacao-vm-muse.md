# Runbook de homologação e retomada — VM Muse

**Data de referência:** 2026-12-06  
**Repositório:** Alex5762/academia-alunos-crud  
**HEAD de referência:** 42e9e94145be30ca17798bc0a92c461a10e9e6ce  
**Ambiente de referência:** VM Muse, Ubuntu 24.04.5 LTS  
**Banco:** schema descartável academia_alunos

> Este é o procedimento de referência para continuar a homologação do FitControl na VM Muse. XAMPP no notebook não é requisito. A homologação registrada aqui é específica do ambiente Linux descartável e não afirma compatibilidade com MariaDB 10.4.32 nem valida o banco pessoal de Windows.

## 1. Base já validada

A instalação limpa foi concluída em MariaDB 10.11.14, PHP 8.2.36 e Apache 2.4.58.

Foram aplicadas uma vez, na ordem documentada, as migrations 001–008 e 015. A cadeia de auditoria foi inicializada/verificada. A inspeção final encontrou 12 tabelas InnoDB, 10 FKs, 1 CHECK, 8 triggers, dois alunos fictícios e duas revisões legadas pendentes, sem matrículas inventadas.

A CI pós-merge da PR #25 terminou com 13/13 jobs aprovados: 12 jobs da CI Foundation e Playwright E2E.

Consulte o relatório detalhado em `docs/relatorio-homologacao-vm-muse-2026-12-06.md`.

## 2. Preflight obrigatório a cada sessão

O sandbox da VM já reiniciou e perdeu ferramentas, diretórios e dados em sessões anteriores. Portanto, nenhum estado de processo, pacote, diretório, configuração ou banco pode ser presumido persistente.

Antes de qualquer operação:

1. Confirme que a VM Muse está disponível e que o usuário/ambiente é o esperado.
2. Confirme o repositório/árvore de trabalho e leia o HEAD local com `git rev-parse HEAD`; compare com a referência do GitHub.
3. Confirme versões com `php -v`, `mariadb --version` e `apache2 -v`.
4. Confirme processos/serviços e acesso HTTP local.
5. Confirme se `~/workspace/fitcontrol-vm/` existe.
6. Confirme se o banco descartável `academia_alunos` existe e se o usuário dedicado consegue autenticar por TCP.
7. Confirme se `config/database.local.php` existe sem imprimir seu conteúdo; verifique apenas se está ignorado pelo Git.
8. Se qualquer componente ou o datadir do banco tiver desaparecido, pare e faça um plano de reinstalação do ambiente descartável antes de executar SQL.

**Nunca presuma que o banco foi preservado após reinício do sandbox.** A evidência do relatório continua válida como histórico da execução, mas não prova que o banco ainda existe na sessão atual.

## 3. Perfil do ambiente de referência

| Componente | Versão validada |
|---|---|
| Ubuntu | 24.04.5 LTS |
| PHP CLI | 8.2.36 |
| MariaDB | 10.11.14 |
| Apache | 2.4.58 |

Extensões verificadas: PDO, pdo_mysql, mysqli, mysqlnd, mbstring, curl, xml, zip, sodium, openssl e opcache.

A tabela `alunos` ficou InnoDB pelo padrão do servidor. O arquivo `banco.sql` ainda não declara `ENGINE=InnoDB` explicitamente; a melhoria recomendada é tratada como alteração de código separada, não como requisito já implementado.

## 4. Banco descartável e credenciais

- O banco `academia_alunos` usado na homologação pertence exclusivamente à VM descartável.
- O usuário dedicado `fitcontrol@127.0.0.1` foi usado para conexão TCP da aplicação.
- A senha fica em `config/database.local.php`, ignorado pelo Git; nunca exiba nem compartilhe esse arquivo.
- Durante a criação inicial, esse usuário recebeu `CREATE ON *.*` além dos privilégios do schema, somente para viabilizar o preparo. **Não replique esse privilégio global em ambientes permanentes.** Em instalação duradoura, separe conta administrativa de migration e conta de execução com privilégios mínimos.

Não use nem aponte esse perfil para bancos reais, compartilhados ou do notebook Windows.

## 5. Estado esperado do schema após a instalação limpa

| Migration | Resultado esperado já observado |
|---|---|
| 001 | `usuarios`, `auditoria`, UNIQUE de e-mail de usuário |
| 002 | `usuarios.deve_trocar_senha` |
| 003 | `login_tentativas` |
| 004 | `alunos.ativo`, índice `idx_alunos_ativo_nome` |
| 005 | `planos`, `matriculas`, `revisoes_legado`, `controle_importacao_legado`, `revisoes_legado_eventos` e FKs |
| 006 | corte em `controle_importacao_legado`, duas revisões `PENDENTE_REVISAO` |
| 007 | `usuarios.perfil`, índice e `usuarios_perfis_eventos` |
| 008 | tabelas de integridade e oito triggers |
| 015 | CHECK `chk_alunos_ativo_boolean`; preflight de status = 0 |
| 016 | **Fora do escopo deste ciclo; não executar nem consultar duplicidades.** |

O marcador `evento_legado_baseline` foi inserido antes da migration 008. O inicializador `scripts/inicializar-integridade-auditoria.php` criou o marco no evento #1, confirmou a integridade e foi reexecutado sem alteração.

Se o banco ainda existir, use consultas somente leitura para conferir sua identidade, tabelas, engines, colunas, índices, constraints e triggers. Se o resultado divergir da tabela acima, não execute novamente a migration que pareça faltar sem analisar o estado parcial.

## 6. Limites explícitos desta etapa

Não executar nesta retomada:

- Migration 016.
- Consulta de diagnóstico de duplicidades de e-mail.
- Smoke tests manuais dos Blocos 01/02.
- Scripts da pasta `tests/`.
- Operações no banco pessoal do notebook Windows.
- Homologação HTTPS/proxy real sem ambiente e endereços confirmados.

Esses itens foram excluídos ou não realizados no relatório de 06/12/2026. Não os marque como concluídos, não os reexecute por conta própria e não amplie o escopo sem decisão explícita.

## 7. Melhoria técnica de InnoDB — concluída na PR #27

A recomendação histórica desta seção foi implementada e integrada à `main` pela PR [#27](https://github.com/Alex5762/academia-alunos-crud/pull/27), merge commit `3438d21f4aeb628b70a79bb411ae1aa50c110e28`.

- `banco.sql` declara explicitamente `ENGINE=InnoDB` na criação da tabela `alunos`.
- `tests/migration-block-03.sh` verifica `information_schema.TABLES.ENGINE = InnoDB` logo após importar o schema base.
- A CI da PR #27 e a CI pós-merge foram aprovadas com 14/14 checks cada, em MySQL 8.0 e MariaDB 10.11.

**Limite importante:** a declaração vale para novas criações do schema base. `CREATE TABLE IF NOT EXISTS` não converte a engine de tabelas já existentes. Nenhuma conversão de banco persistente foi executada. Não reaplique schema ou migrations ao banco existente para tentar corrigir a engine; faça primeiro backup verificável, inventário e plano específico de migração.

## 8. Critério de conclusão

A evidência de instalação limpa na VM Muse está concluída. Isso não significa que todos os testes funcionais do produto foram realizados. Mantenha separadas estas afirmações:

- Instalação limpa na VM: aprovada.
- Diagnóstico estrutural do banco descartável: aprovado.
- CI pós-merge da PR #25: 13/13 jobs aprovados.
- Smoke tests manuais dos Blocos 01/02: não realizados neste ciclo.
- Migration 016: fora de escopo.
- Banco pessoal Windows/XAMPP: não inspecionado nem alterado.
- HTTPS/proxy real: não homologado.

Preserve o relatório histórico mesmo que a VM seja destruída. Ao retomar, confirme o estado real da VM primeiro e nunca repita DDL sobre banco de estado desconhecido.
