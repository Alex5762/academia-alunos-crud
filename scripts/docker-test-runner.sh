#!/usr/bin/env bash
set -Eeuo pipefail

suite="${1:-}"
[[ "${DB_HOST:-}" == "test-database" ]] || { echo "Recusando: host não é o MariaDB isolado de teste." >&2; exit 2; }
[[ "${DB_NAME:-}" == "academia_alunos" ]] || { echo "Recusando: schema inesperado." >&2; exit 2; }
[[ "${DB_USER:-}" == "root" && -n "${FITCONTROL_TEST_DB_PASSWORD:-}" && "${DB_PASSWORD:-}" == "$FITCONTROL_TEST_DB_PASSWORD" ]] || {
  echo "Recusando: credenciais não correspondem ao serviço descartável." >&2; exit 2;
}

mysql_cli() { mysql --protocol=tcp --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" "$@"; }
reset_schema() {
  mysql_cli -e 'DROP DATABASE IF EXISTS academia_alunos; CREATE DATABASE academia_alunos CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;'
}
apply_foundation() {
  mysql_cli < banco.sql
  for migration in 001_authentication_audit.sql 002_force_password_change.sql 003_login_rate_limit.sql 004_student_status.sql; do
    mysql_cli < "database/migrations/$migration"
  done
}
apply_pre_chain() {
  apply_foundation
  mysql_cli < database/migrations/005_plans_enrollments_schema.sql
  mysql_cli < database/migrations/007_administrative_roles.sql
}
install_clean() {
  apply_pre_chain
  mysql_cli academia_alunos -e "INSERT INTO auditoria (usuario_id, acao, entidade, entidade_id) VALUES (NULL, 'evento_legado_baseline', 'sistema', NULL)"
  for migration in 008_audit_integrity_chain.sql 015_student_status_constraint.sql 009_attendance_checkins.sql 010_financeiro.sql 011_pagamento_idempotencia.sql 012_pagamentos_append_only.sql 013_financeiro_valores_positivos.sql; do
    mysql_cli < "database/migrations/$migration"
  done
  php scripts/inicializar-integridade-auditoria.php
}
run_pure() {
  local php_file
  local test
  local failed=0
  while IFS= read -r -d '' php_file; do php -l "$php_file" >/dev/null; done < <(find . -type f -name '*.php' -not -path './.git/*' -print0)
  echo "Sintaxe PHP: OK"
  for test in tests/database-configuration.php tests/password-policy.php tests/access-control.php tests/request-security-context.php tests/enrollment-interval.php tests/enrollment-period-calculator.php tests/enrollment-status.php tests/finance-dashboard-status.php tests/finance-money-format.php tests/report-period.php; do
    if ! php "$test"; then
      echo "Falha no teste puro: $test" >&2
      failed=1
    fi
  done
  return "$failed"
}
provision_test_user() {
  local provision_output
  provision_output="$(printf '%s\n%s\n' 'Usuário de Teste Local' 'provision-ci@example.test' | php scripts/provisionar-usuario.php)"
  FITCONTROL_TEST_PASSWORD="$(printf '%s\n' "$provision_output" | sed -n 's/^Senha temporária (copie agora): //p')"
  [[ "${#FITCONTROL_TEST_PASSWORD}" -eq 32 ]] || { echo "Senha temporária de fixture inválida." >&2; exit 1; }
  export FITCONTROL_TEST_PASSWORD
  printf '%s' "$FITCONTROL_TEST_PASSWORD" | php tests/assert-user-provisioned.php
}
run_migration_006() {
  reset_schema
  apply_pre_chain
  mysql_cli academia_alunos -e "INSERT INTO alunos (nome,telefone,email,plano) VALUES ('Fixture legado A','21990000001','legacy-a@example.test','Plano antigo'),('Fixture legado B','21990000002','legacy-b@example.test','Plano antigo')"
  mysql_cli < database/migrations/006_import_legacy_review.sql
  test "$(mysql_cli academia_alunos --batch --skip-column-names -e 'SELECT COUNT(*) FROM revisoes_legado')" = 2
  test "$(mysql_cli academia_alunos --batch --skip-column-names -e 'SELECT COUNT(*) FROM matriculas')" = 0
  echo "Migration 006 com fixtures legadas: OK"

  reset_schema
  apply_pre_chain
  mysql_cli < database/migrations/006_import_legacy_review.sql
  test "$(mysql_cli academia_alunos --batch --skip-column-names -e 'SELECT ultimo_aluno_id FROM controle_importacao_legado WHERE id=1')" = 0
  test "$(mysql_cli academia_alunos --batch --skip-column-names -e 'SELECT COUNT(*) FROM revisoes_legado')" = 0
  echo "Migration 006 sem legado: OK"
}
run_migration_016() {
  reset_schema
  apply_foundation
  mysql_cli < database/migrations/015_student_status_constraint.sql
  bash tests/migration-student-email-unique.sh
}
run_foundation() {
  reset_schema
  export DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD
  bash tests/prepare-foundation-database.sh
  php tests/database-audit-integrity.php
  php tests/database-login-rate-limit.php
  php tests/database-user-account-administration.php
  reset_schema
  bash tests/prepare-foundation-database.sh
  provision_test_user
  bash tests/foundation-http.sh
  bash tests/foundation-account-http.sh
}
run_block03() {
  reset_schema
  export DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD
  bash tests/prepare-block-03-test-database.sh
  for test in tests/database-enrollment-creation.php tests/database-enrollment-cancellation.php tests/database-enrollment-concurrency.php tests/database-legacy-enrollment-rectification.php tests/database-legacy-review-decision.php tests/database-legacy-review-rectification-concurrency.php tests/database-legacy-rectification-decision-concurrency.php tests/database-plan-management.php tests/database-plan-authorization-concurrency.php tests/database-plan-lock-concurrency.php; do
    php "$test"
  done
  php tests/database-enrollment-authorization-concurrency.php enrollments.create
  php tests/database-enrollment-authorization-concurrency.php enrollments.cancel
}
run_attendance() {
  reset_schema
  export DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD
  bash tests/prepare-attendance-test-database.sh
  php tests/database-attendance-checkin.php
  php tests/database-attendance-concurrency.php
  provision_test_user
  export BASE_URL=http://127.0.0.1:8081
  bash tests/attendance-http.sh
}
run_finance() {
  reset_schema
  export DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD
  bash tests/prepare-finance-test-database.sh
  php tests/database-finance.php
  reset_schema
  MYSQL_HOST="$DB_HOST" MYSQL_PORT="$DB_PORT" MYSQL_USER="$DB_USER" MYSQL_DATABASE="$DB_NAME" bash tests/migration-block-03.sh
  provision_test_user
  for migration in 009_attendance_checkins.sql 010_financeiro.sql 011_pagamento_idempotencia.sql 012_pagamentos_append_only.sql 013_financeiro_valores_positivos.sql; do
    mysql_cli < "database/migrations/$migration"
  done
  export FITCONTROL_BLOCK_03=1 BASE_URL=http://127.0.0.1:8080
  bash tests/foundation-http.sh
  bash tests/finance-http.sh
}
run_backup() {
  [[ "${FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE:-}" == "1" ]] || {
    echo "FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE=1 é obrigatório até para o banco descartável." >&2; exit 2;
  }
  install_clean
  bash tests/backup-restore-smoke.sh
}

case "$suite" in
  pure) run_pure ;;
  installation) install_clean ;;
  migration-006) run_migration_006 ;;
  migration-016) run_migration_016 ;;
  foundation) run_foundation ;;
  block-03) run_block03 ;;
  attendance) run_attendance ;;
  finance) run_finance ;;
  backup) run_backup ;;
esac
