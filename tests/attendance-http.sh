#!/usr/bin/env bash
set -Eeuo pipefail

BASE_URL="${BASE_URL:-http://127.0.0.1:8081}"
ADMIN_PASSWORD="${FITCONTROL_TEST_PASSWORD:?FITCONTROL_TEST_PASSWORD ausente}"
NEW_PASSWORD="SenhaAttendanceHTTP-2026!"
TMP_DIR="$(mktemp -d)"
JAR="$TMP_DIR/admin.cookies"
SERVER_LOG="$TMP_DIR/php-server.log"
SERVER_PID=""

cleanup() {
    if [[ -n "$SERVER_PID" ]]; then kill "$SERVER_PID" >/dev/null 2>&1 || true; fi
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT
fail() { echo "FALHA: $1" >&2; cat "$SERVER_LOG" >&2 || true; exit 1; }
get_token() {
    local token
    token="$(grep -oE 'name="token" value="[^"]+"' "$1" | head -n 1 | sed -E 's/.*value="([^"]+)"/\1/')"
    [[ -n "$token" ]] || fail "Token CSRF não encontrado em $1"
    printf '%s' "$token"
}
db_value() {
    SQL_QUERY="$1" php -r '
        $dsn = sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4", getenv("DB_HOST"), getenv("DB_PORT"), getenv("DB_NAME"));
        $pdo = new PDO($dsn, getenv("DB_USER"), getenv("DB_PASSWORD"), [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
        echo $pdo->query(getenv("SQL_QUERY"))->fetchColumn();
    '
}

# Cria fixtures somente no banco descartável desta execução.
STUDENT_ID="$(php <<'PHP'
<?php
$dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_PORT'), getenv('DB_NAME'));
$pdo = new PDO($dsn, getenv('DB_USER'), getenv('DB_PASSWORD'), [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$suffix = bin2hex(random_bytes(6));
$student = $pdo->prepare('INSERT INTO alunos (nome, telefone, email, plano, ativo) VALUES (?, ?, ?, ?, 1)');
$student->execute(['Aluno HTTP Frequência', '2177'.$suffix, 'attendance-http-'.$suffix.'@example.invalid', 'Plano HTTP']);
$studentId = (int) $pdo->lastInsertId();
$localNow = new DateTimeImmutable('now', new DateTimeZone('America/Sao_Paulo'));
$utc = static fn(DateTimeImmutable $date): string => $date->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
$enrollment = $pdo->prepare("INSERT INTO matriculas (aluno_id, plano_id, plano_nome_contratado, valor_contratado, duracao_contratada_valor, duracao_contratada_unidade, inicio_em, fim_exclusivo_em, dia_referencia_calendario, cancelada_em, origem) VALUES (?, NULL, 'Plano HTTP', NULL, NULL, NULL, ?, ?, NULL, NULL, 'LEGADO')");
$enrollment->execute([$studentId, $utc($localNow->modify('-1 day')), $utc($localNow->modify('+30 days'))]);
echo $studentId;
PHP
)"
[[ "$STUDENT_ID" =~ ^[1-9][0-9]*$ ]] || fail "Fixture de aluno/matrícula não foi criada."

PHP_CLI_SERVER_WORKERS=8 php -S 127.0.0.1:8081 -t . >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
for attempt in $(seq 1 30); do
    if curl -sS "$BASE_URL/login.php" -o /dev/null; then break; fi
    sleep 1
done

ANON_PAGE="$(curl -sS -o "$TMP_DIR/anonymous.html" -w '%{http_code}' "$BASE_URL/checkins.php")"
[[ "$ANON_PAGE" == "303" ]] || fail "Acesso anônimo à frequência deveria redirecionar para login; recebeu $ANON_PAGE."
GET_METHOD="$(curl -sS -o "$TMP_DIR/get-endpoint.txt" -w '%{http_code}' "$BASE_URL/registrar-checkin.php")"
[[ "$GET_METHOD" == "405" ]] || fail "Endpoint de check-in deveria rejeitar GET com 405; recebeu $GET_METHOD."

# Primeiro acesso do administrador provisionado pela suíte.
curl -fsS -c "$JAR" -b "$JAR" "$BASE_URL/login.php" -o "$TMP_DIR/login.html"
TOKEN="$(get_token "$TMP_DIR/login.html")"
curl -fsS -L -c "$JAR" -b "$JAR" "$BASE_URL/login.php" \
    --data-urlencode "token=$TOKEN" \
    --data-urlencode "email=provision-ci@example.test" \
    --data-urlencode "senha=$ADMIN_PASSWORD" \
    -o "$TMP_DIR/first-access.html"
grep -Fq 'Crie sua senha pessoal' "$TMP_DIR/first-access.html" || fail "Administrador não chegou à troca obrigatória de senha."
TOKEN="$(get_token "$TMP_DIR/first-access.html")"
curl -fsS -L -c "$JAR" -b "$JAR" "$BASE_URL/trocar-senha.php" \
    --data-urlencode "token=$TOKEN" \
    --data-urlencode "senha_atual=$ADMIN_PASSWORD" \
    --data-urlencode "nova_senha=$NEW_PASSWORD" \
    --data-urlencode "confirmacao=$NEW_PASSWORD" \
    -o "$TMP_DIR/dashboard.html"
grep -Fq 'Cadastro de alunos' "$TMP_DIR/dashboard.html" || fail "Administrador não chegou ao painel após trocar senha."
grep -Fq 'href="checkins.php">Frequência</a>' "$TMP_DIR/dashboard.html" || fail "Navegação não exibiu Frequência para perfil autorizado."

curl -fsS -b "$JAR" -c "$JAR" "$BASE_URL/checkins.php" -o "$TMP_DIR/checkins-before.html"
grep -Fq "value=\"$STUDENT_ID\"" "$TMP_DIR/checkins-before.html" || fail "Aluno elegível não apareceu no formulário de check-in."
grep -Fq 'Histórico de presenças' "$TMP_DIR/checkins-before.html" || fail "Tela de frequência não exibiu o histórico."

TOKEN="$(get_token "$TMP_DIR/checkins-before.html")"
INVALID_CSRF="$(curl -sS -o "$TMP_DIR/invalid-csrf.html" -w '%{http_code}' -b "$JAR" -c "$JAR" "$BASE_URL/registrar-checkin.php" \
    --data-urlencode "token=token-invalido" --data-urlencode "aluno_id=$STUDENT_ID")"
[[ "$INVALID_CSRF" == "403" ]] || fail "POST com CSRF inválido deveria retornar 403; recebeu $INVALID_CSRF."
[[ "$(db_value "SELECT COUNT(*) FROM checkins WHERE aluno_id = $STUDENT_ID")" == "0" ]] || fail "CSRF inválido persistiu check-in."

SUCCESS_STATUS="$(curl -sS -o "$TMP_DIR/checkin-created.html" -w '%{http_code}' -b "$JAR" -c "$JAR" "$BASE_URL/registrar-checkin.php" \
    --data-urlencode "token=$TOKEN" --data-urlencode "aluno_id=$STUDENT_ID")"
[[ "$SUCCESS_STATUS" == "303" ]] || fail "Check-in válido deveria redirecionar com 303; recebeu $SUCCESS_STATUS."
[[ "$(db_value "SELECT COUNT(*) FROM checkins WHERE aluno_id = $STUDENT_ID")" == "1" ]] || fail "Check-in válido não foi persistido exatamente uma vez."
[[ "$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='checkin_registrado' AND entidade='checkins' AND entidade_id = (SELECT id FROM checkins WHERE aluno_id = $STUDENT_ID)")" == "1" ]] || fail "Check-in não gerou exatamente um evento de auditoria."

curl -fsS -b "$JAR" -c "$JAR" "$BASE_URL/checkins.php" -o "$TMP_DIR/checkins-after.html"
grep -Fq 'Aluno HTTP Frequência' "$TMP_DIR/checkins-after.html" || fail "Histórico não exibiu o check-in recém-criado."
grep -Fq 'Check-in #' "$TMP_DIR/checkins-after.html" || fail "Mensagem de sucesso não foi exibida após o redirect."
# Após o check-in, o aluno deixa a lista elegível e o formulário some.
# Obtemos o token CSRF ainda ativo no formulário de logout do painel.
curl -fsS -b "$JAR" -c "$JAR" "$BASE_URL/index.php" -o "$TMP_DIR/dashboard-after.html"
TOKEN="$(get_token "$TMP_DIR/dashboard-after.html")"
DUPLICATE_STATUS="$(curl -sS -o "$TMP_DIR/checkin-duplicate.html" -w '%{http_code}' -b "$JAR" -c "$JAR" "$BASE_URL/registrar-checkin.php" \
    --data-urlencode "token=$TOKEN" --data-urlencode "aluno_id=$STUDENT_ID")"
[[ "$DUPLICATE_STATUS" == "303" ]] || fail "Duplicidade diária deveria retornar ao histórico com 303; recebeu $DUPLICATE_STATUS."
[[ "$(db_value "SELECT COUNT(*) FROM checkins WHERE aluno_id = $STUDENT_ID")" == "1" ]] || fail "Tentativa duplicada criou outro check-in."
[[ "$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='checkin_registrado' AND entidade='checkins' AND entidade_id = (SELECT id FROM checkins WHERE aluno_id = $STUDENT_ID)")" == "1" ]] || fail "Tentativa duplicada criou auditoria de sucesso indevida."

INVALID_FILTER="$(curl -sS -o "$TMP_DIR/invalid-filter.html" -w '%{http_code}' -b "$JAR" -c "$JAR" "$BASE_URL/checkins.php?de=2026-02-31&ate=2026-03-01")"
[[ "$INVALID_FILTER" == "400" ]] || fail "Filtro com data impossível deveria retornar 400; recebeu $INVALID_FILTER."

# Fluxo adicional como GESTOR, com conta e aluno exclusivos desta execução.
# A conta é criada diretamente no banco descartável do job e nunca em ambiente persistente.
MANAGER_PASSWORD="GestorAttendanceHTTP-2026!"
MANAGER_JAR="$TMP_DIR/manager.cookies"
MANAGER_FIXTURE="$(MANAGER_PASSWORD="$MANAGER_PASSWORD" php <<'PHP'
<?php
require_once __DIR__ . '/../src/Security/PasswordPolicy.php';
$dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST'), getenv('DB_PORT'), getenv('DB_NAME'));
$pdo = new PDO($dsn, getenv('DB_USER'), getenv('DB_PASSWORD'), [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$passwordHash = \FitControl\Security\PasswordPolicy::hash((string) getenv('MANAGER_PASSWORD'));
$suffix = bin2hex(random_bytes(6));
$email = 'attendance-manager-'.$suffix.'@example.invalid';
$user = $pdo->prepare("INSERT INTO usuarios (nome, email, senha_hash, ativo, perfil, deve_trocar_senha) VALUES (?, ?, ?, 1, 'GESTOR', 0)");
$user->execute(['Gestor HTTP Frequência', $email, $passwordHash]);
$student = $pdo->prepare('INSERT INTO alunos (nome, telefone, email, plano, ativo) VALUES (?, ?, ?, ?, 1)');
$student->execute(['Aluno HTTP Gestor', '2188'.$suffix, 'attendance-manager-student-'.$suffix.'@example.invalid', 'Plano HTTP Gestor']);
$studentId = (int) $pdo->lastInsertId();
$localNow = new DateTimeImmutable('now', new DateTimeZone('America/Sao_Paulo'));
$utc = static fn(DateTimeImmutable $date): string => $date->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
$enrollment = $pdo->prepare("INSERT INTO matriculas (aluno_id, plano_id, plano_nome_contratado, valor_contratado, duracao_contratada_valor, duracao_contratada_unidade, inicio_em, fim_exclusivo_em, dia_referencia_calendario, cancelada_em, origem) VALUES (?, NULL, 'Plano HTTP Gestor', NULL, NULL, NULL, ?, ?, NULL, NULL, 'LEGADO')");
$enrollment->execute([$studentId, $utc($localNow->modify('-1 day')), $utc($localNow->modify('+30 days'))]);
echo $email, PHP_EOL, $studentId, PHP_EOL;
PHP
)"
mapfile -t MANAGER_FIXTURE_VALUES <<< "$MANAGER_FIXTURE"
MANAGER_EMAIL="${MANAGER_FIXTURE_VALUES[0]:-}"
MANAGER_STUDENT_ID="${MANAGER_FIXTURE_VALUES[1]:-}"
[[ "$MANAGER_EMAIL" == attendance-manager-* ]] || fail "Conta de teste GESTOR não foi criada."
[[ "$MANAGER_STUDENT_ID" =~ ^[1-9][0-9]*$ ]] || fail "Fixture de aluno do perfil GESTOR não foi criada."

curl -fsS -c "$MANAGER_JAR" -b "$MANAGER_JAR" "$BASE_URL/login.php" -o "$TMP_DIR/manager-login.html"
TOKEN="$(get_token "$TMP_DIR/manager-login.html")"
MANAGER_LOGIN_STATUS="$(curl -sS -o "$TMP_DIR/manager-dashboard.html" -w '%{http_code}' -L -c "$MANAGER_JAR" -b "$MANAGER_JAR" "$BASE_URL/login.php" \
    --data-urlencode "token=$TOKEN" \
    --data-urlencode "email=$MANAGER_EMAIL" \
    --data-urlencode "senha=$MANAGER_PASSWORD")"
[[ "$MANAGER_LOGIN_STATUS" == "200" ]] || fail "Login HTTP do GESTOR não retornou 200; recebeu $MANAGER_LOGIN_STATUS."
grep -Fq 'Cadastro de alunos' "$TMP_DIR/manager-dashboard.html" || fail "GESTOR não chegou ao painel após login."
grep -Fq 'href="checkins.php">Frequência</a>' "$TMP_DIR/manager-dashboard.html" || fail "Navegação não exibiu Frequência para perfil GESTOR."

MANAGER_PAGE_STATUS="$(curl -sS -o "$TMP_DIR/manager-checkins.html" -w '%{http_code}' -b "$MANAGER_JAR" -c "$MANAGER_JAR" "$BASE_URL/checkins.php")"
[[ "$MANAGER_PAGE_STATUS" == "200" ]] || fail "GESTOR não conseguiu abrir a frequência; recebeu HTTP $MANAGER_PAGE_STATUS."
grep -Fq "value=\"$MANAGER_STUDENT_ID\"" "$TMP_DIR/manager-checkins.html" || fail "Aluno elegível do GESTOR não apareceu no formulário."
TOKEN="$(get_token "$TMP_DIR/manager-checkins.html")"
MANAGER_CHECKIN_STATUS="$(curl -sS -o "$TMP_DIR/manager-checkin-created.html" -w '%{http_code}' -b "$MANAGER_JAR" -c "$MANAGER_JAR" "$BASE_URL/registrar-checkin.php" \
    --data-urlencode "token=$TOKEN" --data-urlencode "aluno_id=$MANAGER_STUDENT_ID")"
[[ "$MANAGER_CHECKIN_STATUS" == "303" ]] || fail "GESTOR não conseguiu registrar check-in; recebeu HTTP $MANAGER_CHECKIN_STATUS."
[[ "$(db_value "SELECT COUNT(*) FROM checkins WHERE aluno_id = $MANAGER_STUDENT_ID")" == "1" ]] || fail "Check-in do GESTOR não foi persistido exatamente uma vez."
[[ "$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='checkin_registrado' AND entidade='checkins' AND entidade_id = (SELECT id FROM checkins WHERE aluno_id = $MANAGER_STUDENT_ID)")" == "1" ]] || fail "Check-in do GESTOR não gerou exatamente um evento de auditoria."

echo "Bloco 04 HTTP: administrador e GESTOR autenticados; frequência, CSRF, check-in, auditoria, duplicidade e filtros: OK"
