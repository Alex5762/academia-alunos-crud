#!/usr/bin/env bash
set -Eeuo pipefail
BASE_URL="${BASE_URL:-http://127.0.0.1:8080}"
ADMIN_PASSWORD="SenhaAdminVoluntaria-2026!"
OPERATOR_PASSWORD="SenhaOperadorNova-2026!"
TMP_DIR="$(mktemp -d)"
ADMIN_JAR="$TMP_DIR/admin.cookies"
OPERATOR_JAR="$TMP_DIR/operator.cookies"
SERVER_LOG="$TMP_DIR/php-server.log"
SERVER_PID=""
cleanup() {
  if [[ -n "$SERVER_PID" ]]; then
    kill "$SERVER_PID" >/dev/null 2>&1 || true
    wait "$SERVER_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT
fail() { echo "FALHA FINANCEIRO HTTP: $1" >&2; exit 1; }
db_value() {
  SQL_QUERY="$1" php -r '
    $dsn=sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4",getenv("DB_HOST"),getenv("DB_PORT"),getenv("DB_NAME"));
    $pdo=new PDO($dsn,getenv("DB_USER"),getenv("DB_PASSWORD"),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION]);
    echo $pdo->query(getenv("SQL_QUERY"))->fetchColumn();
  '
}
get_token() {
  local token
  token="$(grep -oE 'name="token" value="[^"]+"' "$1" | head -n1 | sed -E 's/.*value="([^"]+)"/\1/')"
  [[ -n "$token" ]] || fail "Token CSRF não encontrado."
  printf '%s' "$token"
}
login() {
  local jar="$1" email="$2" password="$3" prefix="$4" token
  curl -fsS -c "$jar" -b "$jar" "$BASE_URL/login.php" -o "$TMP_DIR/$prefix-login.html"
  token="$(get_token "$TMP_DIR/$prefix-login.html")"
  curl -fsS -L -c "$jar" -b "$jar" "$BASE_URL/login.php" \
    --data-urlencode "token=$token" --data-urlencode "email=$email" \
    --data-urlencode "senha=$password" -o "$TMP_DIR/$prefix-home.html"
  grep -Fq 'Cadastro de alunos' "$TMP_DIR/$prefix-home.html" || fail "Login de $prefix não concluiu."
}
php -S 127.0.0.1:8080 -t . >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
SERVER_READY=0
for attempt in $(seq 1 30); do
  if ! kill -0 "$SERVER_PID" >/dev/null 2>&1; then
    cat "$SERVER_LOG" >&2 || true
    fail "Servidor PHP encerrou antes de ficar pronto."
  fi
  if curl -fsS "$BASE_URL/login.php" -o /dev/null; then
    SERVER_READY=1
    break
  fi
  sleep 1
done
[[ "$SERVER_READY" == "1" ]] || {
  cat "$SERVER_LOG" >&2 || true
  fail "Servidor PHP não ficou disponível em $BASE_URL; verifique se a porta 8080 está livre."
}

login "$ADMIN_JAR" "provision-ci@example.test" "$ADMIN_PASSWORD" admin
PAGE_CODE="$(curl -sS -o "$TMP_DIR/finance.html" -w '%{http_code}' -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/financeiro.php")"
[[ "$PAGE_CODE" == "200" ]] || fail "Administrador deveria abrir financeiro.php; HTTP $PAGE_CODE."
grep -Fq 'Recebido no período' "$TMP_DIR/finance.html" || fail "Resumo financeiro não foi renderizado."
GET_PAYMENT="$(curl -sS -o /dev/null -w '%{http_code}' -b "$ADMIN_JAR" "$BASE_URL/registrar-pagamento.php")"
GET_CANCEL="$(curl -sS -o /dev/null -w '%{http_code}' -b "$ADMIN_JAR" "$BASE_URL/cancelar-cobranca.php")"
[[ "$GET_PAYMENT" == "405" && "$GET_CANCEL" == "405" ]] || fail "Endpoints POST aceitaram método GET."
TOKEN="$(get_token "$TMP_DIR/admin-home.html")"
CSRF_CODE="$(curl -sS -o /dev/null -w '%{http_code}' -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/registrar-pagamento.php" \
  --data-urlencode "token=invalid" --data-urlencode "cobranca_id=1" --data-urlencode "valor=1.00" \
  --data-urlencode "forma_pagamento=PIX" --data-urlencode "data_pagamento=$(TZ=America/Sao_Paulo date +%F)" \
  --data-urlencode "chave_idempotencia=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")"
[[ "$CSRF_CODE" == "403" ]] || fail "POST sem CSRF deveria retornar 403; HTTP $CSRF_CODE."

CHARGE_ID="$(php -r '
require "src/Domain/Enrollment/EnrollmentPeriodCalculator.php";
require "src/Domain/Enrollment/EnrollmentInterval.php";
require "src/Domain/Enrollment/EnrollmentCreationService.php";
$pdo=new PDO(sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4",getenv("DB_HOST"),getenv("DB_PORT"),getenv("DB_NAME")),getenv("DB_USER"),getenv("DB_PASSWORD"),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]);
$student=(int)$pdo->query("SELECT id FROM alunos WHERE email=\"foundation-http@example.test\" AND ativo=1 LIMIT 1")->fetchColumn();
$plan=(int)$pdo->query("SELECT id FROM planos WHERE nome=\"Plano HTTP Bloco 03\" AND situacao=\"ATIVO\" ORDER BY id DESC LIMIT 1")->fetchColumn();
$actor=(int)$pdo->query("SELECT id FROM usuarios WHERE email=\"provision-ci@example.test\" LIMIT 1")->fetchColumn();
if($student<1||$plan<1||$actor<1){fwrite(STDERR,"Fixtures base não encontradas.\n");exit(2);}
$start=(new DateTimeImmutable("now",new DateTimeZone("America/Sao_Paulo")))->modify("+150 days")->setTime(9,0);
$service=new FitControl\Domain\Enrollment\EnrollmentCreationService($pdo,static fn()=>new DateTimeImmutable("now",new DateTimeZone("America/Sao_Paulo")));
$enrollment=$service->create($student,$plan,$actor,$start);
$q=$pdo->prepare("SELECT id FROM cobrancas WHERE matricula_id=:id");$q->execute(["id"=>$enrollment]);echo $q->fetchColumn();
')"
[[ "$CHARGE_ID" =~ ^[1-9][0-9]*$ ]] || fail "Não foi possível preparar cobrança de teste."
curl -fsS -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/financeiro.php?inicio=$(TZ=America/Sao_Paulo date +%F)&fim=$(TZ=America/Sao_Paulo date -d '+180 days' +%F)" -o "$TMP_DIR/finance-charge.html"
grep -Fq "Cobrança #$CHARGE_ID" "$TMP_DIR/finance-charge.html" || fail "Cobrança de teste não aparece na tela."
TOKEN="$(get_token "$TMP_DIR/finance-charge.html")"
KEY="0123456789abcdef0123456789abcdef"
PAY_DATE="$(TZ=America/Sao_Paulo date +%F)"
curl -fsS -L -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/registrar-pagamento.php" \
  --data-urlencode "token=$TOKEN" --data-urlencode "cobranca_id=$CHARGE_ID" \
  --data-urlencode "valor=25,00" --data-urlencode "forma_pagamento=PIX" \
  --data-urlencode "data_pagamento=$PAY_DATE" --data-urlencode "chave_idempotencia=$KEY" \
  --data-urlencode "observacao=Pagamento HTTP de teste" -o "$TMP_DIR/payment.html"
grep -Fq 'registrado com sucesso' "$TMP_DIR/payment.html" || fail "Pagamento HTTP não foi confirmado."
PAYMENT_ID="$(db_value "SELECT id FROM pagamentos WHERE cobranca_id=$CHARGE_ID AND chave_idempotencia='$KEY'")"
[[ "$PAYMENT_ID" =~ ^[1-9][0-9]*$ ]] || fail "Pagamento não persistido."
AUDIT="$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='pagamento_registrado' AND entidade='pagamentos' AND entidade_id=$PAYMENT_ID")"
[[ "$AUDIT" == "1" ]] || fail "Pagamento deveria gerar uma auditoria."
curl -fsS -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/financeiro.php?inicio=$(TZ=America/Sao_Paulo date +%F)&fim=$(TZ=America/Sao_Paulo date -d '+180 days' +%F)" -o "$TMP_DIR/finance-repeat.html"
TOKEN="$(get_token "$TMP_DIR/finance-repeat.html")"
curl -fsS -L -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/registrar-pagamento.php" \
  --data-urlencode "token=$TOKEN" --data-urlencode "cobranca_id=$CHARGE_ID" \
  --data-urlencode "valor=25.00" --data-urlencode "forma_pagamento=PIX" \
  --data-urlencode "data_pagamento=$PAY_DATE" --data-urlencode "chave_idempotencia=$KEY" \
  --data-urlencode "observacao=Pagamento HTTP de teste" -o "$TMP_DIR/payment-repeat.html"
COUNT="$(db_value "SELECT COUNT(*) FROM pagamentos WHERE cobranca_id=$CHARGE_ID AND chave_idempotencia='$KEY'")"
AUDIT_AFTER="$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='pagamento_registrado' AND entidade='pagamentos' AND entidade_id=$PAYMENT_ID")"
[[ "$COUNT" == "1" && "$AUDIT_AFTER" == "1" ]] || fail "Reenvio idempotente duplicou pagamento ou auditoria."
curl -fsS -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/financeiro.php?inicio=$(TZ=America/Sao_Paulo date +%F)&fim=$(TZ=America/Sao_Paulo date -d '+180 days' +%F)" -o "$TMP_DIR/finance-conflict.html"
TOKEN="$(get_token "$TMP_DIR/finance-conflict.html")"
curl -fsS -L -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/registrar-pagamento.php" \
  --data-urlencode "token=$TOKEN" --data-urlencode "cobranca_id=$CHARGE_ID" \
  --data-urlencode "valor=26.00" --data-urlencode "forma_pagamento=PIX" \
  --data-urlencode "data_pagamento=$PAY_DATE" --data-urlencode "chave_idempotencia=$KEY" \
  --data-urlencode "observacao=Payload diferente" -o "$TMP_DIR/payment-conflict.html"
grep -Fq 'chave de idempotência já foi utilizada' "$TMP_DIR/payment-conflict.html" || fail "Payload diferente com a mesma chave não foi rejeitado."

login "$OPERATOR_JAR" "operator-http@example.test" "$OPERATOR_PASSWORD" operator
OPERATOR_PAGE="$(curl -sS -o /dev/null -w '%{http_code}' -b "$OPERATOR_JAR" "$BASE_URL/financeiro.php")"
OPERATOR_POST="$(curl -sS -o /dev/null -w '%{http_code}' -b "$OPERATOR_JAR" -c "$OPERATOR_JAR" "$BASE_URL/registrar-pagamento.php" \
  --data-urlencode "token=ignored" --data-urlencode "cobranca_id=$CHARGE_ID" \
  --data-urlencode "valor=1.00" --data-urlencode "forma_pagamento=PIX" \
  --data-urlencode "data_pagamento=$PAY_DATE" --data-urlencode "chave_idempotencia=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb")"
[[ "$OPERATOR_PAGE" == "403" && "$OPERATOR_POST" == "403" ]] || fail "Operador deveria receber 403 na tela e no endpoint financeiro."

# Segunda matrícula isolada: cancelar a matrícula agendada e depois a cobrança sem pagamentos.
CANCEL_CHARGE_ID="$(php -r '
require "src/Domain/Enrollment/EnrollmentPeriodCalculator.php";
require "src/Domain/Enrollment/EnrollmentInterval.php";
require "src/Domain/Enrollment/EnrollmentStatus.php";
require "src/Domain/Enrollment/EnrollmentCreationService.php";
require "src/Domain/Enrollment/EnrollmentCancellationService.php";
$pdo=new PDO(sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4",getenv("DB_HOST"),getenv("DB_PORT"),getenv("DB_NAME")),getenv("DB_USER"),getenv("DB_PASSWORD"),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]);
$q=$pdo->prepare("SELECT id FROM alunos WHERE email=? AND ativo=1 LIMIT 1");
$q->execute(["foundation-http@example.test"]);
$student=(int)$q->fetchColumn();
$q=$pdo->prepare("SELECT id FROM planos WHERE nome=? AND situacao=? ORDER BY id DESC LIMIT 1");
$q->execute(["Plano HTTP Bloco 03","ATIVO"]);
$plan=(int)$q->fetchColumn();
$q=$pdo->prepare("SELECT id FROM usuarios WHERE email=? LIMIT 1");
$q->execute(["provision-ci@example.test"]);
$actor=(int)$q->fetchColumn();
$clock=static fn()=>new DateTimeImmutable("now",new DateTimeZone("America/Sao_Paulo"));
$start=$clock()->modify("+240 days")->setTime(9,0);
$enrollment=(new \FitControl\Domain\Enrollment\EnrollmentCreationService($pdo,$clock))->create($student,$plan,$actor,$start);
(new \FitControl\Domain\Enrollment\EnrollmentCancellationService($pdo,$clock))->cancel($student,$enrollment,$actor,"Fixture de teste financeiro");
$q=$pdo->prepare("SELECT id FROM cobrancas WHERE matricula_id=?");
$q->execute([$enrollment]);
echo $q->fetchColumn();
')"
[[ "$CANCEL_CHARGE_ID" =~ ^[1-9][0-9]*$ ]] || fail "Não foi possível preparar cobrança cancelável."
curl -fsS -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/financeiro.php?inicio=$(TZ=America/Sao_Paulo date +%F)&fim=$(TZ=America/Sao_Paulo date -d '+300 days' +%F)" -o "$TMP_DIR/finance-cancel.html"
grep -Fq "Cobrança #$CANCEL_CHARGE_ID" "$TMP_DIR/finance-cancel.html" || fail "Cobrança cancelável não aparece na tela."
TOKEN="$(get_token "$TMP_DIR/finance-cancel.html")"
curl -fsS -L -b "$ADMIN_JAR" -c "$ADMIN_JAR" "$BASE_URL/cancelar-cobranca.php" \
  --data-urlencode "token=$TOKEN" --data-urlencode "cobranca_id=$CANCEL_CHARGE_ID" \
  --data-urlencode "motivo=Cancelamento HTTP de teste" -o "$TMP_DIR/charge-cancel.html"
grep -Fq 'Cobrança cancelada com sucesso' "$TMP_DIR/charge-cancel.html" || fail "Cancelamento HTTP da cobrança não foi confirmado."
CANCELLED_AT="$(db_value "SELECT cancelada_em_utc FROM cobrancas WHERE id=$CANCEL_CHARGE_ID")"
CANCEL_AUDIT="$(db_value "SELECT COUNT(*) FROM auditoria WHERE acao='cobranca_cancelada' AND entidade='cobrancas' AND entidade_id=$CANCEL_CHARGE_ID")"
[[ -n "$CANCELLED_AT" && "$CANCEL_AUDIT" == "1" ]] || fail "Cancelamento não persistiu ou não gerou auditoria."

php -r '
require "src/Security/AuditIntegrityChain.php";
$pdo=new PDO(sprintf("mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4",getenv("DB_HOST"),getenv("DB_PORT"),getenv("DB_NAME")),getenv("DB_USER"),getenv("DB_PASSWORD"),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION]);
$result=\FitControl\Security\AuditIntegrityChain::verify($pdo);
if (!$result["ok"]) { fwrite(STDERR,$result["message"]."\\n"); exit(1); }
echo "Cadeia SHA-256: ".$result["chained_count"]." evento(s) verificado(s).\\n";
' || fail "A cadeia SHA-256 de auditoria ficou inconsistente."

echo "Bloco 05 HTTP: tela, período, pagamento, idempotência, auditoria, CSRF, método, RBAC e integridade: OK"
