#!/bin/sh
set -eu

case "${DB_USER:-}" in
  ''|*[!A-Za-z0-9_]*) echo "DB_USER aceita somente letras, números e _" >&2; exit 1 ;;
esac
case "${DB_PASSWORD:-}" in
  ''|*[!A-Za-z0-9_-]*) echo "DB_PASSWORD aceita somente letras, números, _ e -" >&2; exit 1 ;;
esac

mariadb --user=root --password="$MARIADB_ROOT_PASSWORD" --database="$MARIADB_DATABASE" <<SQL
CREATE USER IF NOT EXISTS '${DB_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
GRANT SELECT, INSERT, UPDATE, DELETE ON \`${MARIADB_DATABASE}\`.* TO '${DB_USER}'@'%';
FLUSH PRIVILEGES;
SQL
