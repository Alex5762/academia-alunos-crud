# Runbook alternativo de homologação local — FitControl / XAMPP

> **Aviso de escopo:** a homologação atual usa a VM Muse como ambiente de referência; XAMPP no notebook não é requisito. Este runbook foi preservado como alternativa opcional para outro ambiente e não é o procedimento principal desta etapa. Para a retomada atual, consulte `docs/runbook-homologacao-vm-muse.md` e o relatório `docs/relatorio-homologacao-vm-muse-2026-12-06.md`.

**Referência:** 2026-12-06  
**Repositório:** `Alex5762/academia-alunos-crud`  
**Escopo:** implantação controlada e smoke tests dos Blocos 01, 02 e 03 em ambiente local XAMPP.

> Este documento é o procedimento operacional atual. Ele complementa o README e substitui, para a preparação do banco atual, a sequência histórica incompleta da seção 6 do documento `pre-merge-checklist-bloco-01-2026-11-24.md`. Não execute migrations com base nos snapshots históricos daquele checklist.

## 1. Estado inicial e limites

- As implementações dos Blocos 01, 02 e 03 estão integradas na `main`.
- A CI pós-merge da consolidação documental (PR #24) terminou com 12/12 jobs da CI Foundation e o job Playwright E2E aprovados.
- Os testes de banco e migrations executam em bancos descartáveis do GitHub Actions. Eles não validam nem alteram o banco local do XAMPP.
- Esta etapa ainda não está homologada operacionalmente até que backup, inspeção do banco, migrations necessárias, provisionamento, smoke tests e revisão de perfis tenham evidência registrada.
- Frequência, financeiro, grade, dashboard e relatórios continuam fora do escopo implementado desta etapa.

**Não fazem parte deste runbook:** aplicar migrations automaticamente, reparar schema parcial por tentativa, apagar/mesclar dados legados, alterar credenciais reais no Git ou testar scripts da pasta `tests/` em banco persistente.

## 2. Portão zero — atualizar e identificar o ambiente

1. Atualize o clone local a partir de `origin/main` e confirme que está na branch `main`. Registre o SHA local com `git rev-parse HEAD`.
2. Confirme que o diretório do projeto está em `htdocs` e que Apache e MySQL/MariaDB iniciaram sem erros.
3. Confirme a versão real do PHP pela saída de `php -v` no terminal e a versão do servidor SQL pela consulta da seção 4. O projeto requer PHP 8.2+, MySQL 8.0 ou MariaDB 10.11; a migration 015 requer MySQL 8.0.16+ ou MariaDB 10.11.
4. Copie `config/database.local.example.php` para `config/database.local.php`, se ainda não existir, e ajuste a conexão local.
5. O schema esperado é obrigatoriamente `academia_alunos`: `banco.sql` e os arquivos SQL usam `CREATE DATABASE` / `USE academia_alunos`. Não altere somente o nome no arquivo PHP esperando redirecionar as migrations.
6. Não compartilhe senha, arquivo `database.local.php`, dumps com dados pessoais ou capturas que exponham e-mails/telefones reais.

Se a conexão do PHP aponta para outro host, porta ou banco, interrompa a preparação antes de executar SQL.

## 3. Backup verificável antes de qualquer alteração

1. Identifique se o banco é local descartável, local com dados que precisam ser preservados ou compartilhado. Não prossiga sobre produção ou banco compartilhado sem autorização específica.
2. Suspenda gravações da aplicação durante a janela de backup e migrations.
3. Exporte o schema completo `academia_alunos`, incluindo tabelas, dados, índices, constraints e triggers. Inclua rotinas e eventos se existirem.
4. Guarde o arquivo fora de `htdocs` e fora do repositório.
5. Confirme que o arquivo não está vazio, que o dump pode ser lido e, preferencialmente, restaure-o em um schema descartável para provar que é recuperável.
6. Registre data, tamanho, local seguro, versão do banco e resultado da verificação/restauração.

**Gate:** sem backup completo e verificável, não executar nenhuma migration, importação ou comando de provisionamento.

## 4. Diagnóstico somente leitura do banco

Conecte-se ao servidor correto pelo phpMyAdmin ou cliente SQL. Selecione `academia_alunos` e execute primeiro apenas consultas de leitura.

### 4.1 Identidade e engine

```sql
SELECT
    DATABASE() AS banco_selecionado,
    VERSION() AS versao_servidor,
    @@version_comment AS produto;

SELECT
    TABLE_NAME,
    ENGINE,
    TABLE_ROWS
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'academia_alunos'
ORDER BY TABLE_NAME;

SELECT
    TABLE_NAME,
    ENGINE
FROM information_schema.TABLES
WHERE TABLE_SCHEMA = 'academia_alunos'
  AND TABLE_NAME = 'alunos';
```

A tabela `alunos` precisa usar InnoDB antes da migration 005, pois ela cria chaves estrangeiras que referenciam essa tabela. Se não for InnoDB, pare e planeje uma conversão controlada, após backup; não remova as FKs para contornar o problema.

### 4.2 Colunas, índices, constraints e triggers

```sql
SELECT
    TABLE_NAME,
    COLUMN_NAME,
    COLUMN_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'academia_alunos'
ORDER BY TABLE_NAME, ORDINAL_POSITION;

SELECT
    TABLE_NAME,
    INDEX_NAME,
    COLUMN_NAME,
    NON_UNIQUE
FROM information_schema.STATISTICS
WHERE TABLE_SCHEMA = 'academia_alunos'
ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX;

SELECT
    TABLE_NAME,
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE
FROM information_schema.TABLE_CONSTRAINTS
WHERE CONSTRAINT_SCHEMA = 'academia_alunos'
ORDER BY TABLE_NAME, CONSTRAINT_TYPE, CONSTRAINT_NAME;

SELECT
    TRIGGER_NAME,
    EVENT_OBJECT_TABLE,
    ACTION_TIMING,
    EVENT_MANIPULATION
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = 'academia_alunos'
ORDER BY EVENT_OBJECT_TABLE, TRIGGER_NAME;
```

Compare os resultados com a matriz de objetos da seção 5. Os arquivos SQL não constituem uma atualização idempotente completa: várias migrations usam `ALTER TABLE`, criação de triggers sem guarda ou objetos que só devem existir uma vez. Se algum objeto aparecer parcialmente, não tente executar o arquivo novamente para “ver se passa”.

### 4.3 Pré-verificações de dados (somente se as colunas existirem)

Antes da migration 015:

```sql
SELECT COUNT(*) AS status_invalidos
FROM alunos
WHERE ativo NOT IN (0, 1);
```

O resultado precisa ser zero.

Antes da migration 016:

```sql
SELECT
    email,
    COUNT(*) AS quantidade
FROM alunos
GROUP BY email
HAVING COUNT(*) > 1
ORDER BY quantidade DESC, email;
```

A consulta agrupa conforme a collation da coluna. O resultado precisa estar vazio para que a constraint UNIQUE seja criada. A migration não apaga, mescla nem reescreve alunos. Resolva qualquer colisão por decisão humana e com os dados preservados antes de continuar.

Se `usuarios.perfil` já existir, revise individualmente as contas:

```sql
SELECT id, nome, email, ativo, perfil
FROM usuarios
ORDER BY id;
```

Execute essa última consulta somente depois de confirmar que a coluna `perfil` existe. A migration 007 atribui `ADMINISTRADOR` às contas que já existiam quando a coluna foi criada; reduza os privilégios indevidos pelo fluxo autorizado da aplicação, preservando a auditoria.

## 5. Matriz de reconhecimento das migrations

Use esta matriz para comparar o schema e os dados existentes. A ausência de um objeto não prova, isoladamente, que uma migration nunca foi iniciada; falhas parciais precisam ser investigadas.

| Migration | Objetos/efeitos esperados após conclusão |
|---|---|
| `001_authentication_audit.sql` | Tabelas `usuarios` e `auditoria` |
| `002_force_password_change.sql` | Coluna `usuarios.deve_trocar_senha` |
| `003_login_rate_limit.sql` | Tabela `login_tentativas` |
| `004_student_status.sql` | Coluna `alunos.ativo` e índice `idx_alunos_ativo_nome` |
| `005_plans_enrollments_schema.sql` | Tabelas `planos`, `matriculas`, `revisoes_legado`, `controle_importacao_legado` e `revisoes_legado_eventos`; FKs para `alunos`/outras tabelas |
| `006_import_legacy_review.sql` | Registro `id = 1` em `controle_importacao_legado` e revisões iniciais dos alunos existentes até o corte registrado |
| `007_administrative_roles.sql` | Coluna `usuarios.perfil`, índice `idx_usuarios_perfil_ativo` e tabela `usuarios_perfis_eventos` |
| `008_audit_integrity_chain.sql` | Tabelas `auditoria_integridade_estado` e `auditoria_integridade_eventos`, além dos triggers de proteção/encadeamento |
| `015_student_status_constraint.sql` | CHECK `chk_alunos_ativo_boolean` em `alunos` |
| `016_student_email_unique.sql` | Restrição/índice UNIQUE `uq_alunos_email` em `alunos.email` |

Não há autorização para inferir ou completar automaticamente uma instalação parcial. Se o banco tiver uma mistura de objetos, preserve os resultados das consultas e faça uma análise específica antes de decidir a próxima operação.

## 6. Sequência de instalação/atualização

**Escolha o caminho somente após a seção 4.**

### Caminho A — instalação nova, banco comprovadamente vazio

1. Crie/import o schema com `banco.sql`.
2. Confirme novamente o schema `academia_alunos` e a engine InnoDB da tabela `alunos`.
3. Execute cada migration uma única vez, na ordem abaixo:
   1. `database/migrations/001_authentication_audit.sql`
   2. `database/migrations/002_force_password_change.sql`
   3. `database/migrations/003_login_rate_limit.sql`
   4. `database/migrations/004_student_status.sql`
   5. `database/migrations/005_plans_enrollments_schema.sql`
   6. `database/migrations/006_import_legacy_review.sql`
   7. `database/migrations/007_administrative_roles.sql`
4. Antes da migration 008, grave o marcador histórico uma única vez:
   ```sql
   INSERT INTO auditoria (usuario_id, acao, entidade, entidade_id)
   VALUES (NULL, 'evento_legado_baseline', 'sistema', NULL);
   ```
5. Execute `database/migrations/008_audit_integrity_chain.sql`.
6. Execute `database/migrations/015_student_status_constraint.sql` após confirmar o preflight de status e a versão suportada do servidor.
7. Execute `database/migrations/016_student_email_unique.sql` após confirmar que não há colisões de e-mail.
8. Na raiz do projeto, execute `php scripts/inicializar-integridade-auditoria.php` e confirme que a saída informa integridade confirmada.
9. Revise a existência de contas e perfis. Se não houver Administrador legítimo, execute `php scripts/provisionar-usuario.php` pelo terminal e guarde a senha temporária em canal seguro.

### Caminho B — banco existente ou com migrations parciais

1. Não importe `banco.sql` sobre o banco existente.
2. Não execute a sequência completa por tentativa.
3. Faça backup verificável e reúna o inventário das seções 4 e 5.
4. Compare cada migration com o schema e os dados efetivamente existentes; identifique objetos criados parcialmente e se a carga 006 já registrou seu corte.
5. Se houver divergência, erro parcial, trigger inesperado, engine incompatível, duplicidade ou dúvida sobre a história do banco, pare aqui. Não remova objetos nem invente rollback SQL.
6. Só depois de uma revisão específica determine quais migrations faltam e como aplicá-las. Registre a decisão antes de alterar o banco.

**Atenção ao histórico:** 001/002/003/004/005/007/008/015/016 contêm DDL que não deve ser repetido sem confirmação explícita de estado. A carga 006 tem controle de corte, mas isso não transforma o arquivo em script de atualização genérica.

## 7. Auditoria e provisionamento

- O marcador `evento_legado_baseline` precisa existir antes de instalar os triggers da migration 008. Após a 008, inserções diretas em `auditoria` são bloqueadas pelos triggers; a aplicação deve escrever pela cadeia transacional.
- Após a migration 008, execute `php scripts/inicializar-integridade-auditoria.php` exclusivamente pelo terminal. O script inicializa o marco quando necessário e verifica a integridade; não o execute pelo navegador.
- A migration 007 pode elevar contas preexistentes a Administrador. Revise a lista completa e ajuste perfis por meio da aplicação para manter o histórico auditável.
- `php scripts/provisionar-usuario.php` é CLI-only, cria a conta como Administrador e gera uma senha temporária exibida uma única vez. Só execute quando o endereço não estiver cadastrado e a necessidade de provisionamento estiver confirmada.
- Não cole a senha temporária em issues, PRs, documentos versionados, prints ou mensagens públicas.

## 8. Smoke tests locais — após a preparação do banco

Use contas de teste e dados fictícios. Registre o resultado sem expor dados pessoais.

### Bloco 01 — autenticação e segurança

- [ ] Acesso anônimo é encaminhado ao login.
- [ ] Primeiro login exige troca da senha temporária.
- [ ] Logout encerra a sessão.
- [ ] Alteração voluntária de senha revoga sessões paralelas.
- [ ] Administrador, Gestor e Operador veem e executam somente ações autorizadas.
- [ ] Falhas repetidas de login ativam o rate limit.
- [ ] Eventos esperados aparecem na auditoria e a verificação da cadeia permanece íntegra.

### Bloco 02 — gestão de alunos

- [ ] Cadastrar aluno de teste com e-mail único.
- [ ] Editar dados e pesquisar por nome, e-mail e telefone.
- [ ] Filtrar Ativos, Inativos e Todos.
- [ ] Inativar e reativar aluno; confirmar estado, histórico e auditoria.
- [ ] Tentar cadastrar/editar com e-mail duplicado e confirmar rejeição sem perda de dados.
- [ ] Conferir detalhes e histórico.

### Bloco 03 — planos, matrículas e legado

- [ ] Criar rascunho de plano e ativá-lo com perfil autorizado.
- [ ] Contratar matrícula para aluno de teste.
- [ ] Conferir snapshot dos dados contratuais e datas.
- [ ] Cancelar matrícula e conferir histórico/auditoria.
- [ ] Abrir fila de revisão de vínculo legado.
- [ ] Registrar decisão válida e conferir matrícula LEGADO e evento.
- [ ] Retificar vigência e confirmar intervalo anterior/novo, horário e idempotência.
- [ ] Confirmar que Operador recebe negação nas operações administrativas restritas.

Faça inspeção visual em viewport desktop e mobile. Não use dados reais de alunos para validar formulários ou screenshots.

## 9. O que não executar no banco persistente

Os scripts abaixo são ferramentas de teste da CI e não são procedimentos de instalação:

- `tests/prepare-foundation-database.sh`
- `tests/prepare-block-03-test-database.sh`
- `tests/migration-block-03.sh`
- `tests/migration-student-status.sh`
- `tests/migration-student-status-constraint.sh`
- `tests/migration-student-email-unique.sh`
- scripts `tests/database-*.php`

Eles preparam/importam schema, criam fixtures e exercitam migrations em bancos descartáveis. Não os execute no banco XAMPP que contém dados de uso.

## 10. HTTPS e cookie de sessão

- No XAMPP local sem TLS, não defina `TRUSTED_PROXY_IPS`; o cookie de sessão não terá o atributo `Secure`, para permitir HTTP local.
- A homologação do cookie `Secure`, de `REMOTE_ADDR`, da lista real `TRUSTED_PROXY_IPS` e da sobrescrita de `X-Forwarded-Proto` é uma etapa separada, em infraestrutura HTTPS/proxy real.
- Não invente IPs de proxy para “testar” a produção. Use somente os endereços confirmados pelo responsável da infraestrutura e restrinja o acesso direto à origem.

## 11. Critérios de conclusão e recuperação

A homologação local só pode ser marcada como concluída quando backup verificável, versão/engine, inventário, migrations necessárias, auditoria, revisão de perfis, provisionamento, smoke tests e evidências estiverem registrados.

Se qualquer migration falhar ou o schema divergir do esperado:
1. interrompa a sequência;
2. mantenha a aplicação sem gravações;
3. preserve erro, saída e inventário;
4. não repita a migration nem remova triggers/tabelas manualmente;
5. avalie restauração do backup e dados escritos após ele antes de qualquer recuperação.

Este runbook não oferece migrations reversas. O backup íntegro e testado é o ponto de recuperação; restaurá-lo exige avaliar as gravações posteriores e decisão explícita do responsável.
