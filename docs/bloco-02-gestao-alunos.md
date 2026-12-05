# Bloco 02 — Gestão de alunos

## Escopo desta entrega

Esta etapa estende o CRUD original sem trazer planos como entidade, matrículas, frequência, financeiro, agenda, relatórios ou o dashboard completo da antiga PR #1.

- Situação binária do aluno: ativo/inativo.
- Listagem padrão somente com alunos ativos; filtros Ativos, Inativos e Todos.
- Pesquisa por nome, e-mail ou telefone.
- Totais independentes de ativos, inativos e total cadastrado.
- Inativação e reativação auditadas; nenhum DELETE físico no fluxo de alunos.
- Detalhes básicos e histórico de eventos de criação, edição, inativação e reativação.

## Banco de dados

1. `004_student_status.sql`: após as migrations 001, 002 e 003, adiciona `alunos.ativo TINYINT(1) NOT NULL DEFAULT 1` e índice `(ativo, nome)`. Os alunos já existentes recebem `ativo = 1`, sem reescrita dos outros campos.
2. `015_student_status_constraint.sql`: depois das migrations 007 e 008, exige `ativo IN (0, 1)`. Requer MySQL 8.0.16+ ou MariaDB 10.11.
3. `016_student_email_unique.sql`: cria a restrição UNIQUE `uq_alunos_email`. A comparação segue a collation de `alunos.email` (no schema atual, `utf8mb4_unicode_ci`, insensível a caixa). A consulta inicial lista colisões; se existirem, o ALTER falha sem apagar ou mesclar registros.

A sequência operacional completa fica: 001, 002, 003, 004, 007, marcador histórico de auditoria, 008, 015 e 016. A migration 015 é aplicada depois da 008 no fluxo integrado porque essa é a sequência consolidada no runbook e no fixture da CI; a migration 016 vem depois da 015. As migrations usam o schema `academia_alunos`, devem ser aplicadas uma única vez e não são uma operação de reexecução livre. Antes de aplicar em banco existente, fazer backup verificável e inspecionar a estrutura/dados. Se a migration 015 encontrar valores inválidos, ela deve falhar sem corrigi-los automaticamente; investigar e decidir explicitamente como tratar esses registros. Se a migration 016 encontrar e-mails duplicados, corrigir os registros com decisão manual antes de executá-la novamente.

## Segurança e comportamento

- `alterar-status-aluno.php` aceita somente POST, exige autenticação, permissão `students.status` e token CSRF.
- O endpoint valida ID e ação, bloqueia a linha com `SELECT ... FOR UPDATE`, altera o estado e grava a auditoria na mesma transação.
- Repetir a solicitação para o estado atual é idempotente e não duplica evento.
- `excluir.php` responde HTTP 410 para todos os métodos e não executa DELETE.
- `detalhes-aluno.php` exige autenticação e `students.view`, valida ID e retorna 400/404 para entradas inválidas/inexistentes.
- A edição não recebe nem altera o campo `ativo`; a mudança de situação tem endpoint separado.
- O e-mail é único por aluno. A validação da aplicação oferece mensagem amigável, e a restrição UNIQUE no banco também protege contra solicitações simultâneas. Telefone não possui restrição UNIQUE.

## Testes automatizados

- `tests/migration-student-status.sh`: insere um aluno legado antes da migration 004, confere preservação de ID/campos e `ativo = 1`, verifica o padrão de novos registros e o índice.
- `tests/migration-student-status-constraint.sh`: testa dados inválidos preexistentes, CHECK, aceitação de 0/1 e rejeição de INSERT/UPDATE inválidos.
- `tests/migration-student-email-unique.sh`: testa colisões legadas, preservação dos registros quando a migration falha, unicidade case-insensitive e rejeição de INSERT/UPDATE duplicados.
- `tests/foundation-http.sh`: cobre GET/CSRF, inativação, reativação, auditoria, detalhes autenticados e aposentadoria da exclusão física.
- A CI acrescenta o job `Block 02 student status` em MySQL 8.0 e MariaDB 10.11.

## Limites e pendências

- A CI usa bancos descartáveis; não aplica migrations no XAMPP/local do responsável.
- Inspeção manual em aparelho físico/navegador instalado continua pendente.
- Não declarar o Bloco 02 concluído antes da revisão do diff, CI verde, integração autorizada e validação local quando o computador estiver disponível.
