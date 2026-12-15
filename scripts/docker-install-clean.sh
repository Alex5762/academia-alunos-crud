#!/usr/bin/env bash
set -Eeuo pipefail

compose=(docker compose --project-name fitcontrol -f compose.yaml)
container="$("${compose[@]}" ps --status running --quiet database)"
[[ -n "$container" ]] || { echo "O serviço MariaDB do Compose FitControl não está ativo." >&2; exit 2; }
project_label="$(docker inspect --format '{{ index .Config.Labels "com.docker.compose.project" }}' "$container")"
service_label="$(docker inspect --format '{{ index .Config.Labels "com.docker.compose.service" }}' "$container")"
image="$(docker inspect --format '{{.Config.Image}}' "$container")"
published="$(docker inspect --format '{{json .HostConfig.PortBindings}}' "$container")"
[[ "$project_label" == "fitcontrol" && "$service_label" == "database" && "$image" == mariadb:10.11 && ( "$published" == "null" || "$published" == "{}" ) ]] || {
  echo "Recusando migration: o alvo não corresponde ao serviço privado MariaDB 10.11 do Compose FitControl." >&2; exit 2;
}

db_exec() {
  "${compose[@]}" exec -T database sh -c 'mariadb --user=root --password="$MARIADB_ROOT_PASSWORD" --database=academia_alunos --batch --skip-column-names "$@"' sh "$@"
}
object_count="$("${compose[@]}" exec -T database sh -c 'mariadb --user=root --password="$MARIADB_ROOT_PASSWORD" --database=academia_alunos --batch --skip-column-names -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=DATABASE()"')"
[[ "$object_count" == "0" ]] || {
  echo "Recusando migration: academia_alunos contém $object_count objeto(s) de tabela. Não é uma instalação limpa." >&2; exit 2;
}

apply() {
  echo "Aplicando $1"
  "${compose[@]}" exec -T database sh -c 'mariadb --user=root --password="$MARIADB_ROOT_PASSWORD"' < "$1"
}

apply banco.sql
for migration in \
  001_authentication_audit.sql \
  002_force_password_change.sql \
  003_login_rate_limit.sql \
  004_student_status.sql \
  005_plans_enrollments_schema.sql \
  007_administrative_roles.sql; do
  apply "database/migrations/$migration"
done

db_exec -e "INSERT INTO auditoria (usuario_id, acao, entidade, entidade_id) VALUES (NULL, 'evento_legado_baseline', 'sistema', NULL)"
apply database/migrations/008_audit_integrity_chain.sql
apply database/migrations/015_student_status_constraint.sql
for migration in \
  009_attendance_checkins.sql \
  010_financeiro.sql \
  011_pagamento_idempotencia.sql \
  012_pagamentos_append_only.sql \
  013_financeiro_valores_positivos.sql; do
  apply "database/migrations/$migration"
done

"${compose[@]}" exec -T web php scripts/inicializar-integridade-auditoria.php
"${compose[@]}" exec -T web php -r '
$pdo = new PDO(sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4", getenv("DB_HOST"), getenv("DB_PORT"), getenv("DB_NAME")), getenv("DB_USER"), getenv("DB_PASSWORD"), [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
echo "PDO conectado ao MariaDB de desenvolvimento: ".$pdo->query("SELECT VERSION()")->fetchColumn().PHP_EOL;
'
echo "Instalação limpa concluída. Migration 006 foi omitida (nenhum legado) e 016 não foi executada."
