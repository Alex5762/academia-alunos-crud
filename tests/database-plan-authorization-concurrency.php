<?php
declare(strict_types=1);

use FitControl\Domain\Enrollment\PlanManagementService;

require_once dirname(__DIR__) . '/src/Domain/Enrollment/PlanManagementService.php';

function planAuthorizationConnection(): PDO
{
    $host = getenv('DB_HOST') ?: '127.0.0.1';
    $port = getenv('DB_PORT') ?: '3306';
    $database = getenv('DB_NAME') ?: 'academia_alunos';
    $username = getenv('DB_USER') ?: 'root';
    $password = getenv('DB_PASSWORD');
    if ($password === false) $password = '';

    return new PDO(
        sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', $host, $port, $database),
        $username,
        $password,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]
    );
}

function assertPlanAuthorization(bool $condition, string $message): void
{
    if (!$condition) throw new RuntimeException($message);
}

function runPlanAuthorizationWorker(int $actorId, string $readyFile): never
{
    $pdo = planAuthorizationConnection();
    $preflight = $pdo->prepare('SELECT ativo, perfil, deve_trocar_senha FROM usuarios WHERE id = :id');
    $preflight->execute(['id' => $actorId]);
    $actor = $preflight->fetch();
    if (!$actor || (int) $actor['ativo'] !== 1 || (int) $actor['deve_trocar_senha'] !== 0
        || !\FitControl\Security\AccessControl::allows((string) $actor['perfil'], 'plans.manage')) {
        throw new RuntimeException('A autorização inicial deveria estar válida.');
    }

    // Identifica a conexão para que o processo principal observe exatamente
    // esta transação, e não qualquer LOCK WAIT existente no banco.
    $connectionId = (int) $pdo->query('SELECT CONNECTION_ID()')->fetchColumn();
    file_put_contents($readyFile, (string) $connectionId);
    $service = new PlanManagementService($pdo);
    try {
        $service->createDraft($actorId, 'Plano após revogação concorrente');
        fwrite(STDOUT, "CREATED\n");
    } catch (DomainException $exception) {
        fwrite(STDOUT, "DENIED\n");
    }
    exit(0);
}

if (($argv[1] ?? '') === '--worker') {
    try {
        $actorId = filter_var($argv[2] ?? null, FILTER_VALIDATE_INT);
        $readyFile = (string) ($argv[3] ?? '');
        if ($actorId === false || $actorId < 1 || $readyFile === '') {
            throw new InvalidArgumentException('Argumentos inválidos para worker.');
        }
        runPlanAuthorizationWorker((int) $actorId, $readyFile);
    } catch (Throwable $exception) {
        fwrite(STDERR, get_class($exception) . ': ' . $exception->getMessage() . PHP_EOL);
        exit(1);
    }
}

$pdo = planAuthorizationConnection();
$actorEmail = 'fitcontrol-plan-auth-race-' . bin2hex(random_bytes(6)) . '@example.invalid';
$readyFile = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'fitcontrol_plan_auth_' . bin2hex(random_bytes(6)) . '.ready';
$process = null;
$pipes = [];

try {
    $pdo->exec(
        "CREATE TABLE planos (
            id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
            nome VARCHAR(100) NOT NULL,
            descricao VARCHAR(255) NULL,
            duracao_valor SMALLINT UNSIGNED NULL,
            duracao_unidade ENUM('DIA','SEMANA','MES') NULL,
            valor_atual DECIMAL(10,2) NULL,
            situacao ENUM('RASCUNHO','ATIVO','INATIVO') NOT NULL DEFAULT 'RASCUNHO',
            criado_em DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
            atualizado_em DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB"
    );
    $user = $pdo->prepare(
        "INSERT INTO usuarios (nome, email, senha_hash, ativo, perfil, deve_trocar_senha)
         VALUES ('Ator corrida planos', :email, :password_hash, 1, 'GESTOR', 0)"
    );
    $user->execute([
        'email' => $actorEmail,
        'password_hash' => password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT),
    ]);
    $actorId = (int) $pdo->lastInsertId();

    // O processo principal ganha o lock antes do worker. O worker confirma
    // que ainda vê GESTOR e, em seguida, bloqueia dentro do guard transacional.
    $pdo->beginTransaction();
    $pdo->query('SELECT id FROM usuarios ORDER BY id FOR UPDATE')->fetchAll(PDO::FETCH_COLUMN);

    $descriptors = [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']];
    $process = proc_open([PHP_BINARY, __FILE__, '--worker', (string) $actorId, $readyFile], $descriptors, $pipes);
    assertPlanAuthorization(is_resource($process), 'Não foi possível iniciar worker de autorização.');
    fclose($pipes[0]);

    $deadline = hrtime(true) + 15_000_000_000;
    while (!is_file($readyFile)) {
        if (hrtime(true) >= $deadline) throw new RuntimeException('Worker não confirmou pré-autorização.');
        usleep(10_000);
    }
    $workerConnectionId = filter_var(trim((string) file_get_contents($readyFile)), FILTER_VALIDATE_INT);
    assertPlanAuthorization(
        $workerConnectionId !== false && $workerConnectionId > 0,
        'Worker não informou um CONNECTION_ID válido.'
    );

    // Observa a conexão exata do worker. Isso evita considerar como prova
    // uma espera de lock não relacionada em outro teste/conexão.
    $workerTransaction = $pdo->prepare(
        'SELECT trx_state, trx_started, trx_wait_started, trx_mysql_thread_id
         FROM information_schema.innodb_trx
         WHERE trx_mysql_thread_id = :worker_id'
    );
    $lockDeadline = hrtime(true) + 15_000_000_000;
    $workerWaitingForAuthorizationLock = false;
    do {
        $workerTransaction->execute(['worker_id' => $workerConnectionId]);
        $transaction = $workerTransaction->fetch();

        if ($transaction && $transaction['trx_state'] === 'LOCK WAIT') {
            $workerWaitingForAuthorizationLock = true;
            break;
        }

        if (hrtime(true) >= $lockDeadline) {
            $processList = $pdo->query('SHOW FULL PROCESSLIST')->fetchAll();
            $workerProcess = null;
            foreach ($processList as $entry) {
                if ((int) $entry['Id'] === (int) $workerConnectionId) {
                    $workerProcess = $entry;
                    break;
                }
            }
            $diagnostic = [
                'connection_id' => (int) $workerConnectionId,
                'innodb_transaction' => $transaction ?: null,
                'processlist' => $workerProcess,
            ];
            throw new RuntimeException(
                'Worker não entrou em LOCK WAIT na conexão identificada: ' .
                json_encode($diagnostic, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES)
            );
        }
        usleep(10_000);
    } while (true);

    assertPlanAuthorization(
        $workerWaitingForAuthorizationLock,
        'A corrida precisa comprovar espera real pelo lock transacional.'
    );

    $revoke = $pdo->prepare("UPDATE usuarios SET perfil = 'OPERADOR' WHERE id = :id");
    $revoke->execute(['id' => $actorId]);
    assertPlanAuthorization($revoke->rowCount() === 1, 'A revogação deveria alterar o perfil do ator.');
    $pdo->commit();

    stream_set_timeout($pipes[1], 15);
    $stdout = stream_get_contents($pipes[1]);
    $stderr = stream_get_contents($pipes[2]);
    fclose($pipes[1]);
    fclose($pipes[2]);
    $exitCode = proc_close($process);
    $process = null;

    assertPlanAuthorization($exitCode === 0, 'Worker falhou: ' . trim($stderr));
    assertPlanAuthorization(trim($stdout) === 'DENIED', 'A operação com autorização obsoleta deveria ser negada: ' . trim($stdout));
    assertPlanAuthorization(
        (int) $pdo->query('SELECT COUNT(*) FROM planos')->fetchColumn() === 0,
        'A requisição concorrente revogada não pode criar plano parcial.'
    );

    echo "Autorização transacional de planos: corrida de revogação reproduzida; operação obsoleta negada sem gravação: OK." . PHP_EOL;
} finally {
    if ($pdo->inTransaction()) $pdo->rollBack();
    if (is_resource($process)) {
        proc_terminate($process);
        foreach ($pipes as $pipe) if (is_resource($pipe)) fclose($pipe);
        proc_close($process);
    }
    @unlink($readyFile);
    $pdo->exec('DROP TABLE IF EXISTS planos');
    $cleanup = $pdo->prepare('DELETE FROM usuarios WHERE email = :email');
    $cleanup->execute(['email' => $actorEmail]);
}
