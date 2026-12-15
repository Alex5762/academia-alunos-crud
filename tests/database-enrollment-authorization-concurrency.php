<?php
declare(strict_types=1);

use FitControl\Security\TransactionalAuthorizationGuard;
use FitControl\Domain\Enrollment\EnrollmentPeriodCalculator;

require_once dirname(__DIR__) . '/src/Security/TransactionalAuthorizationGuard.php';
require_once dirname(__DIR__) . '/src/Domain/Enrollment/EnrollmentPeriodCalculator.php';
require_once dirname(__DIR__) . '/src/Domain/Enrollment/EnrollmentInterval.php';
require_once dirname(__DIR__) . '/src/Domain/Enrollment/EnrollmentStatus.php';
require_once dirname(__DIR__) . '/src/Domain/Enrollment/EnrollmentCreationService.php';
require_once dirname(__DIR__) . '/src/Domain/Enrollment/EnrollmentCancellationService.php';

function enrollmentAuthorizationConnection(): PDO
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

function assertEnrollmentAuthorization(bool $condition, string $message): void
{
    if (!$condition) throw new RuntimeException($message);
}

function runEnrollmentAuthorizationWorker(int $actorId, string $permission, string $readyFile, string $probeTable): never
{
    $pdo = enrollmentAuthorizationConnection();
    $preflight = $pdo->prepare('SELECT ativo, perfil, deve_trocar_senha FROM usuarios WHERE id = :id');
    $preflight->execute(['id' => $actorId]);
    $actor = $preflight->fetch();
    if (!$actor || (int) $actor['ativo'] !== 1 || (int) $actor['deve_trocar_senha'] !== 0
        || !\FitControl\Security\AccessControl::allows((string) $actor['perfil'], $permission)) {
        throw new RuntimeException('A autorização inicial deveria estar válida.');
    }

    try {
        $connectionId = (int) $pdo->query('SELECT CONNECTION_ID()')->fetchColumn();
        file_put_contents($readyFile, (string) $connectionId);
        try {
            $timezone = new DateTimeZone(EnrollmentPeriodCalculator::ACADEMY_TIMEZONE);
            if ($permission === 'enrollments.create') {
                $service = new FitControl\Domain\Enrollment\EnrollmentCreationService(
                    $pdo,
                    static fn (): DateTimeImmutable => new DateTimeImmutable('2099-01-01 08:00:00', $timezone)
                );
                $service->create(
                    2147483000,
                    2147483000,
                    $actorId,
                    new DateTimeImmutable('2099-01-02 09:00:00', $timezone)
                );
            } else {
                $service = new FitControl\Domain\Enrollment\EnrollmentCancellationService(
                    $pdo,
                    static fn (): DateTimeImmutable => new DateTimeImmutable('2099-01-01 08:00:00', $timezone)
                );
                $service->cancel(2147483000, 2147483000, $actorId, 'Teste de revogação concorrente');
            }

            // Se o serviço retornar, a operação foi autorizada e isso é uma falha do teste.
            fwrite(STDOUT, "UNEXPECTED_AUTHORIZED\n");
            exit(2);
        } catch (DomainException $exception) {
            if ($exception->getMessage() !== 'Sua autorização para esta operação não está mais válida.') {
                $pdo->rollBack();
                fwrite(STDERR, "A operação chegou à regra de domínio sem ser barrada pelo guard: "
                    . $exception->getMessage() . "\n");
                exit(2);
            }
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            fwrite(STDOUT, "DENIED_BY_SERVICE_GUARD\n");
        }
    } catch (Throwable $exception) {
        if ($pdo->inTransaction()) $pdo->rollBack();
        throw $exception;
    }
    exit(0);
}

if (($argv[1] ?? '') === '--worker') {
    try {
        $actorId = filter_var($argv[2] ?? null, FILTER_VALIDATE_INT);
        $permission = (string) ($argv[3] ?? '');
        $readyFile = (string) ($argv[4] ?? '');
        $probeTable = (string) ($argv[5] ?? '');
        if ($actorId === false || $actorId < 1 || !in_array($permission, ['enrollments.create', 'enrollments.cancel'], true)
            || $readyFile === '' || !preg_match('/^fitcontrol_enrollment_auth_[a-f0-9]{8}_probe$/D', $probeTable)) {
            throw new InvalidArgumentException('Argumentos inválidos para worker.');
        }
        runEnrollmentAuthorizationWorker((int) $actorId, $permission, $readyFile, $probeTable);
    } catch (Throwable $exception) {
        fwrite(STDERR, get_class($exception) . ': ' . $exception->getMessage() . PHP_EOL);
        exit(1);
    }
}

$permissions = ['enrollments.create', 'enrollments.cancel'];
if (isset($argv[1])) {
    if (!in_array($argv[1], $permissions, true)) {
        throw new InvalidArgumentException('Permissão de matrícula desconhecida.');
    }
    $permissions = [$argv[1]];
}

$pdo = enrollmentAuthorizationConnection();
$actorEmail = 'fitcontrol-enrollment-auth-' . bin2hex(random_bytes(6)) . '@example.invalid';
$prefix = 'fitcontrol_enrollment_auth_' . bin2hex(random_bytes(4));
$probeTable = $prefix . '_probe';
$actorIds = [];

try {
    $pdo->exec("CREATE TABLE {$probeTable} (
        id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        operation VARCHAR(64) NOT NULL
    ) ENGINE=InnoDB");

    foreach ($permissions as $permission) {
        $user = $pdo->prepare(
            "INSERT INTO usuarios (nome, email, senha_hash, ativo, perfil, deve_trocar_senha)
             VALUES ('Ator corrida matrícula', :email, :password_hash, 1, 'GESTOR', 0)"
        );
        $user->execute([
            'email' => str_replace('@', '-' . str_replace('.', '_', $permission) . '@', $actorEmail),
            'password_hash' => password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT),
        ]);
        $actorId = (int) $pdo->lastInsertId();
        $actorIds[] = $actorId;

        $readyFile = sys_get_temp_dir() . DIRECTORY_SEPARATOR . $prefix . '_' . str_replace('.', '_', $permission) . '.ready';
        @unlink($readyFile);
        $process = null;
        $pipes = [];
        $pdo->beginTransaction();

        try {
            $lockActor = $pdo->prepare('SELECT id FROM usuarios WHERE id = :id FOR UPDATE');
            $lockActor->execute(['id' => $actorId]);
            assertEnrollmentAuthorization($lockActor->fetchColumn() !== false, 'Ator da corrida não encontrado.');
            $descriptors = [0 => ['pipe', 'r'], 1 => ['pipe', 'w'], 2 => ['pipe', 'w']];
            $process = proc_open(
                [PHP_BINARY, __FILE__, '--worker', (string) $actorId, $permission, $readyFile, $probeTable],
                $descriptors,
                $pipes
            );
            assertEnrollmentAuthorization(is_resource($process), 'Não foi possível iniciar worker de matrícula.');
            fclose($pipes[0]);

            $deadline = hrtime(true) + 15_000_000_000;
            while (!is_file($readyFile)) {
                if (hrtime(true) >= $deadline) throw new RuntimeException('Worker não confirmou pré-autorização.');
                usleep(10_000);
            }
            $workerConnectionId = (int) trim((string) file_get_contents($readyFile));
            assertEnrollmentAuthorization($workerConnectionId > 0, 'Worker não informou CONNECTION_ID válido.');

            $waitQuery = $pdo->prepare(
                "SELECT trx_state FROM information_schema.innodb_trx
                 WHERE trx_mysql_thread_id = :worker_id"
            );
            $isMariaDb = stripos((string) $pdo->query('SELECT VERSION()')->fetchColumn(), 'mariadb') !== false;
            $mariaDbWaitQuery = $isMariaDb ? $pdo->prepare(
                'SELECT requesting.trx_state
                 FROM information_schema.innodb_lock_waits waits
                 JOIN information_schema.innodb_trx requesting
                   ON requesting.trx_id = waits.requesting_trx_id
                 WHERE requesting.trx_mysql_thread_id = :worker_id'
            ) : null;
            $lockDeadline = hrtime(true) + 15_000_000_000;
            $mariaDbStatusCheckAt = hrtime(true) + 250_000_000;
            $waiting = false;
            do {
                $waitQuery->execute(['worker_id' => $workerConnectionId]);
                $transaction = $waitQuery->fetch();
                $isWaiting = $transaction && $transaction['trx_state'] === 'LOCK WAIT';
                if (!$isWaiting && $mariaDbWaitQuery !== null) {
                    $mariaDbWaitQuery->execute(['worker_id' => $workerConnectionId]);
                    $isWaiting = $mariaDbWaitQuery->fetchColumn() !== false;
                }
                if (!$isWaiting && $isMariaDb && hrtime(true) >= $mariaDbStatusCheckAt) {
                    $status = $pdo->query('SHOW ENGINE INNODB STATUS')->fetch(PDO::FETCH_ASSOC);
                    foreach (explode('---TRANSACTION ', (string) ($status['Status'] ?? '')) as $transactionStatus) {
                        if (str_contains($transactionStatus, 'MariaDB thread id ' . $workerConnectionId)
                            && str_contains($transactionStatus, 'LOCK WAIT')) {
                            $isWaiting = true;
                            break;
                        }
                    }
                    $mariaDbStatusCheckAt = hrtime(true) + 1_000_000_000;
                }
                if ($isWaiting) {
                    $waiting = true;
                    break;
                }
                $workerStatus = proc_get_status($process);
                if (!$workerStatus['running']) {
                    $stdoutEarly = stream_get_contents($pipes[1]);
                    $stderrEarly = stream_get_contents($pipes[2]);
                    throw new RuntimeException(
                        'Worker encerrou antes do LOCK WAIT (exit=' . $workerStatus['exitcode']
                        . '); stdout=' . trim((string) $stdoutEarly)
                        . '; stderr=' . trim((string) $stderrEarly)
                    );
                }
                if (hrtime(true) >= $lockDeadline) {
                    $processList = $pdo->query(
                        'SELECT ID, COMMAND, STATE, INFO FROM information_schema.PROCESSLIST '
                        . 'WHERE ID = ' . $workerConnectionId
                    )->fetch();
                    $innodbStatus = $pdo->query('SHOW ENGINE INNODB STATUS')->fetch(PDO::FETCH_ASSOC);
                    $innodbStatusText = substr((string) ($innodbStatus['Status'] ?? ''), 0, 12000);
                    throw new RuntimeException(
                        'Worker não entrou em LOCK WAIT pelo lock de autorização; estado='
                        . ($transaction['trx_state'] ?? 'sem transação InnoDB')
                        . '; processo=' . json_encode($processList, JSON_UNESCAPED_UNICODE)
                        . '; InnoDB=' . $innodbStatusText
                    );
                }
                usleep(10_000);
            } while (true);

            assertEnrollmentAuthorization($waiting, 'A corrida precisa comprovar espera real pelo lock de autorização.');
            $revoke = $pdo->prepare('UPDATE usuarios SET ativo = 0 WHERE id = :id');
            $revoke->execute(['id' => $actorId]);
            assertEnrollmentAuthorization($revoke->rowCount() === 1, 'A revogação deveria inativar o ator.');
            $pdo->commit();

            stream_set_timeout($pipes[1], 15);
            $stdout = stream_get_contents($pipes[1]);
            $stderr = stream_get_contents($pipes[2]);
            fclose($pipes[1]);
            fclose($pipes[2]);
            $exitCode = proc_close($process);
            $process = null;

            assertEnrollmentAuthorization($exitCode === 0, 'Worker falhou: ' . trim($stderr));
            assertEnrollmentAuthorization(trim($stdout) === 'DENIED_BY_SERVICE_GUARD', 'A operação com autorização revogada deveria ser negada.');
            assertEnrollmentAuthorization(
                (int) $pdo->query("SELECT COUNT(*) FROM {$probeTable} WHERE operation = " . $pdo->quote($permission))->fetchColumn() === 0,
                'A operação revogada não pode deixar gravação parcial.'
            );
            printf("Revogação concorrente %s: LOCK WAIT observado; operação negada sem gravação: OK.\n", $permission);
        } finally {
            if ($pdo->inTransaction()) $pdo->rollBack();
            if (is_resource($process)) {
                proc_terminate($process);
                foreach ($pipes as $pipe) if (is_resource($pipe)) fclose($pipe);
                proc_close($process);
            }
            @unlink($readyFile);
        }
    }
} finally {
    $pdo->exec("DROP TABLE IF EXISTS {$probeTable}");
    if ($actorIds !== []) {
        $placeholders = implode(',', array_fill(0, count($actorIds), '?'));
        $cleanup = $pdo->prepare("DELETE FROM usuarios WHERE id IN ({$placeholders})");
        $cleanup->execute($actorIds);
    }
}
