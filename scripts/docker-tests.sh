#!/usr/bin/env bash
set -Eeuo pipefail

suite="${1:-}"
case "$suite" in
  pure|installation|migration-006|migration-016|foundation|block-03|attendance|finance|backup|all) ;;
  *)
    echo "Uso: bash scripts/docker-tests.sh {pure|installation|migration-006|migration-016|foundation|block-03|attendance|finance|backup|all}" >&2
    exit 2
    ;;
esac

if [[ "$suite" == "all" ]]; then
  result=0
  for item in pure installation migration-006 migration-016 foundation block-03 attendance finance; do
    echo "===== suite: $item ====="
    bash "$0" "$item" || result=1
  done
  exit "$result"
fi

command -v docker >/dev/null 2>&1 || { echo "Docker é obrigatório." >&2; exit 2; }
project="fitcontrol-test-$RANDOM-$$"
test_db_password="$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')"
[[ "$test_db_password" =~ ^[a-f0-9]{64}$ ]] || { echo "Não foi possível gerar senha efêmera para o banco de testes." >&2; exit 2; }
compose=(docker compose --project-name "$project" -f compose.test.yaml)
cleanup() { "${compose[@]}" down --volumes --remove-orphans >/dev/null 2>&1 || true; }
trap cleanup EXIT INT TERM

FITCONTROL_TEST_DB_PASSWORD="$test_db_password" \
FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE="${FITCONTROL_ALLOW_EPHEMERAL_BACKUP_RESTORE:-0}" \
  "${compose[@]}" run --build --rm test-runner "$suite"
