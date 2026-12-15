#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
  printf 'FALHA Docker runtime: %s\n' "$1" >&2
  exit 1
}

command -v docker >/dev/null 2>&1 || fail "Docker CLI é obrigatório."
command -v curl >/dev/null 2>&1 || fail "curl é obrigatório."

image="fitcontrol-runtime-smoke:$$"
container_id=""
temp_dir="$(mktemp -d)"
cleanup() {
  if [[ -n "$container_id" ]]; then
    docker rm --force "$container_id" >/dev/null 2>&1 || true
  fi
  docker image rm "$image" >/dev/null 2>&1 || true
  rm -rf "$temp_dir"
}
trap cleanup EXIT INT TERM

printf '%s\n' '<?php echo "FITCONTROL_APACHE_PHP_OK";' >"$temp_dir/index.php"
chmod 755 "$temp_dir"
chmod 644 "$temp_dir/index.php"
docker build --tag "$image" --file Dockerfile .

runtime_uid="$(docker run --rm --entrypoint id "$image" -u)"
[[ "$runtime_uid" == "33" ]] || fail "A imagem deve iniciar como www-data (UID 33), mas iniciou com UID $runtime_uid."

docker run --rm \
  --volume "$PWD:/var/www/html:ro" \
  --workdir /var/www/html \
  --env GIT_OPTIONAL_LOCKS=0 \
  "$image" \
  sh -ec 'git --version >/dev/null; git status --short --branch >/dev/null'

docker run --rm \
  --user 0:0 \
  --volume "$PWD:/var/www/html:ro" \
  --workdir /var/www/html \
  --env GIT_OPTIONAL_LOCKS=0 \
  "$image" \
  sh -ec 'git --version >/dev/null; git status --short --branch >/dev/null'

container_id="$(docker run --detach \
  --publish 127.0.0.1::8080 \
  --volume "$temp_dir:/var/www/html:ro" \
  "$image")"
host_port="$(docker port "$container_id" 8080/tcp | sed -n 's/.*://p' | head -n 1)"
[[ "$host_port" =~ ^[0-9]+$ ]] || fail "Docker não publicou a porta HTTP de teste."

for attempt in $(seq 1 30); do
  if response="$(curl --fail --silent --show-error "http://127.0.0.1:${host_port}/")"; then
    [[ "$response" == "FITCONTROL_APACHE_PHP_OK" ]] || fail "Apache respondeu, mas PHP não executou a sonda."
    printf 'Runtime www-data, Git e Apache/PHP em 8080: OK\n'
    exit 0
  fi
  sleep 1
done

docker logs "$container_id" >&2 || true
fail "Apache/PHP não respondeu pela porta publicada."
