#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

fail() {
  printf 'FALHA: %s\n' "$1" >&2
  exit 1
}

[[ "$(printenv FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE || true)" == "1" ]] || fail "Defina a autorização explícita para o banco descartável."
[[ "$(printenv DB_NAME || true)" == "academia_alunos" ]] || fail "DB_NAME deve ser exatamente academia_alunos."
[[ "$(printenv DB_USER || true)" == "root" ]] || fail "DB_USER deve ser root no serviço descartável do CI."
[[ "$(printenv DB_PORT || true)" == "3306" ]] || fail "DB_PORT deve ser exatamente 3306."

if [[ "$(printenv GITHUB_ACTIONS || true)" == "true" ]]; then
  [[ "$(printenv DB_HOST || true)" == "127.0.0.1" ]] || fail "DB_HOST deve ser exatamente 127.0.0.1 no CI."
  [[ "$(printenv DB_PASSWORD || true)" == "root" ]] || fail "DB_PASSWORD deve corresponder à credencial descartável do CI."
  [[ "$(printenv GITHUB_REPOSITORY || true)" == "Alex5762/academia-alunos-crud" ]] || fail "Este teste está limitado ao repositório FitControl autorizado."
  [[ "$(printenv GITHUB_RUN_ID || true)" =~ ^[0-9]+$ ]] || fail "GITHUB_RUN_ID ausente ou inválido."
  [[ "$(printenv GITHUB_RUN_ATTEMPT || true)" =~ ^[0-9]+$ ]] || fail "GITHUB_RUN_ATTEMPT ausente ou inválido."
else
  [[ "$(printenv FITCONTROL_ALLOW_DISPOSABLE_DATABASE || true)" == "1" ]] || fail "Execução local exige FITCONTROL_ALLOW_DISPOSABLE_DATABASE=1."
  [[ "$(printenv DB_HOST || true)" == "test-database" ]] || fail "Execução local só aceita o host interno test-database."
  test_db_password="$(printenv FITCONTROL_TEST_DB_PASSWORD || true)"
  [[ -n "$test_db_password" && "$(printenv DB_PASSWORD || true)" == "$test_db_password" ]] || fail "Credencial local não corresponde ao serviço descartável."
  GITHUB_RUN_ID="${GITHUB_RUN_ID:-$$}"
  GITHUB_RUN_ATTEMPT="${GITHUB_RUN_ATTEMPT:-1}"
  [[ "$GITHUB_RUN_ID" =~ ^[0-9]+$ && "$GITHUB_RUN_ATTEMPT" =~ ^[0-9]+$ ]] || fail "Identificador local de restauração inválido."
  export GITHUB_RUN_ID GITHUB_RUN_ATTEMPT
fi

DB_PORT="$(printenv DB_PORT)"
DB_PASSWORD="$(printenv DB_PASSWORD)"
DB_NAME="$(printenv DB_NAME)"
DB_USER="$(printenv DB_USER)"
DB_HOST="$(printenv DB_HOST)"
RESTORE_DB="fitcontrol_restore_${GITHUB_RUN_ID:-$(printenv GITHUB_RUN_ID)}_${GITHUB_RUN_ATTEMPT:-$(printenv GITHUB_RUN_ATTEMPT)}"
[[ "$RESTORE_DB" =~ ^[a-z0-9_]{1,64}$ ]] || fail "Nome do schema temporário inválido."

export DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD MYSQL_PWD="$DB_PASSWORD"

TMP_DIR="$(mktemp -d)"
RESTORE_CREATED=0
cleanup() {
  if [[ "$RESTORE_CREATED" == "1" ]]; then
    mysql --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" \
      -e "DROP DATABASE IF EXISTS \`$RESTORE_DB\`" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

mysql_db() {
  mysql --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" "$@"
}

schema_signature() {
  local schema="$1"
  mysql_db --batch --skip-column-names --raw -e "
    SELECT CONCAT('SCHEMA|', DEFAULT_CHARACTER_SET_NAME, '|', DEFAULT_COLLATION_NAME)
      FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = '$schema'
    UNION ALL
    SELECT CONCAT('TABLE|', TABLE_NAME, '|', COALESCE(ENGINE, ''), '|', TABLE_TYPE, '|', COALESCE(TABLE_COLLATION, ''))
      FROM information_schema.TABLES WHERE TABLE_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('COLUMN|', TABLE_NAME, '|', ORDINAL_POSITION, '|', COLUMN_NAME, '|', COLUMN_TYPE, '|',
                  IS_NULLABLE, '|', HEX(COALESCE(COLUMN_DEFAULT, '')), '|', EXTRA, '|',
                  COALESCE(CHARACTER_SET_NAME, ''), '|', COALESCE(COLLATION_NAME, ''), '|',
                  HEX(COALESCE(GENERATION_EXPRESSION, '')))
      FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('INDEX|', TABLE_NAME, '|', INDEX_NAME, '|', NON_UNIQUE, '|', SEQ_IN_INDEX, '|',
                  COALESCE(COLUMN_NAME, ''), '|', COALESCE(SUB_PART, ''), '|', COALESCE(COLLATION, ''), '|', INDEX_TYPE)
      FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('CONSTRAINT|', TABLE_NAME, '|', CONSTRAINT_NAME, '|', CONSTRAINT_TYPE)
      FROM information_schema.TABLE_CONSTRAINTS WHERE CONSTRAINT_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('KEY_USAGE|', TABLE_NAME, '|', CONSTRAINT_NAME, '|', ORDINAL_POSITION, '|', COLUMN_NAME, '|',
                  COALESCE(REFERENCED_TABLE_NAME, ''), '|', COALESCE(REFERENCED_COLUMN_NAME, ''))
      FROM information_schema.KEY_COLUMN_USAGE WHERE CONSTRAINT_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('REFERENTIAL|', TABLE_NAME, '|', CONSTRAINT_NAME, '|', UPDATE_RULE, '|', DELETE_RULE)
      FROM information_schema.REFERENTIAL_CONSTRAINTS WHERE CONSTRAINT_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('CHECK|', tc.TABLE_NAME, '|', cc.CONSTRAINT_NAME, '|', HEX(cc.CHECK_CLAUSE))
      FROM information_schema.CHECK_CONSTRAINTS cc
      INNER JOIN information_schema.TABLE_CONSTRAINTS tc
        ON tc.CONSTRAINT_SCHEMA = cc.CONSTRAINT_SCHEMA
       AND tc.CONSTRAINT_NAME = cc.CONSTRAINT_NAME
      WHERE cc.CONSTRAINT_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('TRIGGER|', TRIGGER_NAME, '|', EVENT_OBJECT_TABLE, '|', ACTION_TIMING, '|',
                  EVENT_MANIPULATION, '|', ACTION_ORDER, '|', DEFINER, '|', HEX(ACTION_STATEMENT))
      FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('VIEW|', TABLE_NAME, '|', CHECK_OPTION, '|', IS_UPDATABLE, '|', SECURITY_TYPE, '|', HEX(VIEW_DEFINITION))
      FROM information_schema.VIEWS WHERE TABLE_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('ROUTINE|', ROUTINE_NAME, '|', ROUTINE_TYPE, '|', DATA_TYPE, '|', SQL_DATA_ACCESS, '|',
                  SECURITY_TYPE, '|', DEFINER, '|', HEX(COALESCE(ROUTINE_DEFINITION, '')))
      FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = '$schema'
    UNION ALL
    SELECT CONCAT('EVENT|', EVENT_NAME, '|', EVENT_TYPE, '|', STATUS, '|', DEFINER, '|',
                  COALESCE(INTERVAL_VALUE, ''), '|', COALESCE(INTERVAL_FIELD, ''), '|', HEX(EVENT_DEFINITION))
      FROM information_schema.EVENTS WHERE EVENT_SCHEMA = '$schema'
    ORDER BY 1
  " | LC_ALL=C sort
}

data_dump() {
  local schema="$1"
  local output="$2"
  mysqldump --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" \
    --no-create-info --skip-triggers --skip-comments --skip-dump-date \
    --skip-extended-insert --complete-insert --order-by-primary --hex-blob \
    "$schema" > "$output"
}

verify_audit() {
  local schema="$1"
  DB_NAME="$schema" php <<'PHP'
<?php
declare(strict_types=1);
require 'src/Security/AuditIntegrityChain.php';

$dsn = sprintf(
    'mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4',
    getenv('DB_HOST'),
    getenv('DB_PORT'),
    getenv('DB_NAME')
);
$pdo = new PDO($dsn, getenv('DB_USER'), getenv('DB_PASSWORD'), [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
]);
$result = \FitControl\Security\AuditIntegrityChain::verify($pdo);
if (!$result['ok']) {
    fwrite(STDERR, 'Integridade da auditoria inválida: ' . $result['message'] . PHP_EOL);
    exit(1);
}
if ($result['chained_count'] < 1) {
    fwrite(STDERR, 'O teste esperava ao menos um evento encadeado após o marco.' . PHP_EOL);
    exit(1);
}
printf(
    "Auditoria íntegra: baseline=%d, eventos encadeados=%d.\n",
    $result['baseline_count'],
    $result['chained_count']
);
PHP
}

printf 'Verificando integridade inicial da auditoria...\n'
php scripts/inicializar-integridade-auditoria.php

printf 'Inserindo evento de prova pela cadeia transacional...\n'
php <<'PHP'
<?php
declare(strict_types=1);
require 'src/Security/AuditIntegrityChain.php';
$dsn = sprintf(
    'mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4',
    getenv('DB_HOST'),
    getenv('DB_PORT'),
    getenv('DB_NAME')
);
$pdo = new PDO($dsn, getenv('DB_USER'), getenv('DB_PASSWORD'), [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
]);
\FitControl\Security\AuditIntegrityChain::append(
    $pdo,
    null,
    'backup_restore_probe',
    'ci'
);
echo "Evento de prova encadeado.\n";
PHP
verify_audit "$DB_NAME"

printf 'Gerando backup lógico completo (schema, dados, triggers, rotinas e eventos)...\n'
mysqldump --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" \
  --single-transaction --routines --triggers --events --hex-blob \
  --default-character-set=utf8mb4 "$DB_NAME" > "$TMP_DIR/backup.sql"
[[ -s "$TMP_DIR/backup.sql" ]] || fail "O dump ficou vazio."

gzip -n -c "$TMP_DIR/backup.sql" > "$TMP_DIR/backup.sql.gz"
gzip -t "$TMP_DIR/backup.sql.gz" || fail "O arquivo compactado não passou na verificação gzip."
printf 'Backup compactado: %s bytes; SHA-256: ' "$(stat -c '%s' "$TMP_DIR/backup.sql.gz")"
sha256sum "$TMP_DIR/backup.sql.gz" | awk '{print $1}'

printf 'Criando schema de restauração isolado...\n'
SOURCE_CHARSET="$(mysql_db --batch --skip-column-names -e "SELECT DEFAULT_CHARACTER_SET_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = '$DB_NAME'")"
SOURCE_COLLATION="$(mysql_db --batch --skip-column-names -e "SELECT DEFAULT_COLLATION_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = '$DB_NAME'")"
[[ "$SOURCE_CHARSET" =~ ^[A-Za-z0-9_]+$ ]] || fail "Charset de origem inesperado."
[[ "$SOURCE_COLLATION" =~ ^[A-Za-z0-9_]+$ ]] || fail "Collation de origem inesperada."
EXISTS="$(mysql_db --batch --skip-column-names -e "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = '$RESTORE_DB'")"
[[ "$EXISTS" == "0" ]] || fail "O schema de restauração já existe; não será sobrescrito."
mysql_db -e "CREATE DATABASE \`$RESTORE_DB\` CHARACTER SET $SOURCE_CHARSET COLLATE $SOURCE_COLLATION"
RESTORE_CREATED=1

printf 'Restaurando backup no schema isolado...\n'
gzip -dc "$TMP_DIR/backup.sql.gz" \
  | sed "s/USE \`$DB_NAME\`;/USE \`$RESTORE_DB\`;/g" \
  | mysql_db "$RESTORE_DB"

printf 'Comparando estrutura, objetos e dados...\n'
schema_signature "$DB_NAME" > "$TMP_DIR/source-schema.txt"
schema_signature "$RESTORE_DB" > "$TMP_DIR/restore-schema.txt"
diff -u "$TMP_DIR/source-schema.txt" "$TMP_DIR/restore-schema.txt" || fail "A estrutura do schema restaurado diverge da origem."

data_dump "$DB_NAME" "$TMP_DIR/source-data.sql"
data_dump "$RESTORE_DB" "$TMP_DIR/restore-data.sql"
SOURCE_DATA_HASH="$(sha256sum "$TMP_DIR/source-data.sql" | awk '{print $1}')"
RESTORE_DATA_HASH="$(sha256sum "$TMP_DIR/restore-data.sql" | awk '{print $1}')"
[[ "$SOURCE_DATA_HASH" == "$RESTORE_DATA_HASH" ]] || fail "Os dados restaurados divergem da origem."
printf 'Dados equivalentes — SHA-256: %s\n' "$SOURCE_DATA_HASH"

printf 'Verificando novamente a cadeia de auditoria após a restauração...\n'
verify_audit "$RESTORE_DB"

printf 'Backup/restore smoke test: OK — estrutura, dados, objetos e auditoria preservados.\n'
