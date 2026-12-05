#!/usr/bin/env bash
set -Eeuo pipefail
MYSQL_BIN="${MYSQL_BIN:-mysql}"
MYSQL_HOST="${MYSQL_HOST:-${DB_HOST:-127.0.0.1}}"
MYSQL_PORT="${MYSQL_PORT:-${DB_PORT:-3306}}"
MYSQL_USER="${MYSQL_USER:-${DB_USER:-root}}"
MYSQL_DATABASE="${MYSQL_DATABASE:-${DB_NAME:-academia_alunos}}"
MYSQL_PASSWORD="${DB_PASSWORD:-${MYSQL_PWD:-}}"
mysql_cli() { MYSQL_PWD="$MYSQL_PASSWORD" "$MYSQL_BIN" --host="$MYSQL_HOST" --port="$MYSQL_PORT" --user="$MYSQL_USER" --database="$MYSQL_DATABASE" "$@"; }
db_value() { mysql_cli --batch --skip-column-names -e "$1"; }

EMAIL_BASE="student-email-unique@example.test"
EMAIL_VARIANT="STUDENT-EMAIL-UNIQUE@example.test"
EMAIL_CANDIDATE="student-email-update-candidate@example.test"
BASE_ID=""; VARIANT_ID=""; CANDIDATE_ID=""

constraint_count() {
  db_value "SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema='$MYSQL_DATABASE' AND table_name='alunos' AND index_name='uq_alunos_email' AND non_unique=0"
}
cleanup() {
  for id in "$BASE_ID" "$VARIANT_ID" "$CANDIDATE_ID"; do
    [[ "$id" =~ ^[0-9]+$ ]] && db_value "DELETE FROM alunos WHERE id=$id" >/dev/null 2>&1 || true
  done
}
for email in "$EMAIL_BASE" "$EMAIL_VARIANT" "$EMAIL_CANDIDATE"; do
  [[ "$(db_value "SELECT COUNT(*) FROM alunos WHERE email='$email'")" == "0" ]] || { echo "FALHA: fixture já existe: $email" >&2; exit 1; }
done
[[ "$(constraint_count)" == "0" ]] || { echo "FALHA: migration já aplicada." >&2; exit 1; }
trap cleanup EXIT

mysql_cli -e "INSERT INTO alunos (nome,telefone,email,plano,ativo) VALUES
('E-mail base','21990001601','$EMAIL_BASE','Mensal',1),
('E-mail variante','21990001602','$EMAIL_VARIANT','Mensal',1),
('E-mail candidato','21990001603','$EMAIL_CANDIDATE','Mensal',1)"
BASE_ID="$(db_value "SELECT id FROM alunos WHERE nome='E-mail base' ORDER BY id DESC LIMIT 1")"
VARIANT_ID="$(db_value "SELECT id FROM alunos WHERE nome='E-mail variante' ORDER BY id DESC LIMIT 1")"
CANDIDATE_ID="$(db_value "SELECT id FROM alunos WHERE nome='E-mail candidato' ORDER BY id DESC LIMIT 1")"
[[ "$BASE_ID" =~ ^[0-9]+$ ]] && [[ "$VARIANT_ID" =~ ^[0-9]+$ ]] && [[ "$CANDIDATE_ID" =~ ^[0-9]+$ ]] || { echo "FALHA: IDs das fixtures inválidos." >&2; exit 1; }

if mysql_cli < database/migrations/016_student_email_unique.sql >/dev/null 2>&1; then
  echo "FALHA: migration aceitou e-mails legados duplicados." >&2; exit 1
fi
[[ "$(db_value "SELECT COUNT(*) FROM alunos WHERE email='$EMAIL_BASE'")" == "2" ]] || { echo "FALHA: migration alterou registros legados." >&2; exit 1; }
[[ "$(constraint_count)" == "0" ]] || exit 1

db_value "DELETE FROM alunos WHERE id=$VARIANT_ID" >/dev/null
VARIANT_ID=""
mysql_cli < database/migrations/016_student_email_unique.sql
[[ "$(constraint_count)" == "1" ]] || exit 1

if mysql_cli -e "INSERT INTO alunos (nome,telefone,email,plano,ativo) VALUES ('Duplicado','21990001604','Student-Email-Unique@example.test','Mensal',1)" >/dev/null 2>&1; then
  echo "FALHA: INSERT duplicado foi aceito." >&2; exit 1
fi
if mysql_cli -e "UPDATE alunos SET email='$EMAIL_BASE' WHERE id=$CANDIDATE_ID" >/dev/null 2>&1; then
  echo "FALHA: UPDATE duplicado foi aceito." >&2; exit 1
fi
[[ "$(db_value "SELECT email FROM alunos WHERE id=$CANDIDATE_ID")" == "$EMAIL_CANDIDATE" ]] || exit 1
mysql_cli -e "UPDATE alunos SET email=UPPER(email) WHERE id=$BASE_ID"
echo "Migration 016: preservação de legado e unicidade em INSERT/UPDATE: OK"
