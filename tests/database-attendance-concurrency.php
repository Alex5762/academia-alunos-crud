<?php
declare(strict_types=1);

use FitControl\Domain\Attendance\AttendanceCheckinService;
require_once dirname(__DIR__) . '/src/Domain/Attendance/AttendanceCheckinService.php';

function concurrencyPdo(): PDO {
    $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST') ?: '127.0.0.1', getenv('DB_PORT') ?: '3306', getenv('DB_NAME') ?: 'academia_alunos');
    return new PDO($dsn, getenv('DB_USER') ?: 'root', getenv('DB_PASSWORD') ?: '', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC, PDO::ATTR_EMULATE_PREPARES => false]);
}
function concurrencyUtc(string $local): string {
    return (new DateTimeImmutable($local, new DateTimeZone('America/Sao_Paulo')))->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
}

if (($argv[1] ?? '') === 'worker') {
    $studentId = $argv[2] ?? '';\n    $actorId = $argv[3] ?? '';\n    $gate = $argv[4] ?? '';
    $deadline = microtime(true) + 15;
    while (!is_file($gate) && microtime(true) < $deadline) usleep(10000);
    if (!is_file($gate)) { fwrite(STDERR, "barrier timeout\n"); exit(3); }
    try {
        $now = new DateTimeImmutable('2026-11-22 10:00:00', new DateTimeZone('America/Sao_Paulo'));
        $service = new AttendanceCheckinService(concurrencyPdo(), static fn(): DateTimeImmutable => $now);
        $id = $service->register((int)$studentId, (int)$actorId);
        fwrite(STDOUT, "SUCCESS:$id\n");
        exit(0);
    } catch (DomainException $e) {
        fwrite(STDOUT, "REJECTED\n");
        exit(0);
    } catch (Throwable $e) {
        fwrite(STDERR, get_class($e) . ': ' . $e->getMessage() . "\n");
        exit(2);
    }
}

$pdo = concurrencyPdo();
$suffix = bin2hex(random_bytes(6));
$actor = $pdo->prepare('INSERT INTO usuarios (nome,email,senha_hash,ativo) VALUES (?,?,?,1)');
$actor->execute(['Concurrent check-in actor', 'concurrent-actor-'.$suffix.'@example.invalid', password_hash($suffix, PASSWORD_DEFAULT)]);
$actorId = (int)$pdo->lastInsertId();
$student = $pdo->prepare('INSERT INTO alunos (nome,telefone,email,plano,ativo) VALUES (?,?,?,?,1)');
$student->execute(['Concurrent attendance student', '218888'.$suffix, 'concurrent-student-'.$suffix.'@example.invalid', 'Test']);
$studentId = (int)$pdo->lastInsertId();
$enrollment = $pdo->prepare("INSERT INTO matriculas (aluno_id,plano_id,plano_nome_contratado,valor_contratado,duracao_contratada_valor,duracao_contratada_unidade,inicio_em,fim_exclusivo_em,dia_referencia_calendario,cancelada_em,origem) VALUES (?,NULL,'Concurrent test',NULL,NULL,NULL,?,?,NULL,NULL,'LEGADO')");
$enrollment->execute([$studentId, concurrencyUtc('2026-11-01 00:00:00'), concurrencyUtc('2026-12-01 00:00:00')]);

$gate = sys_get_temp_dir() . '/fitcontrol-attendance-' . bin2hex(random_bytes(8));
$command = escapeshellarg(PHP_BINARY) . ' ' . escapeshellarg(__FILE__) . ' worker '
    . escapeshellarg((string)$studentId) . ' ' . escapeshellarg((string)$actorId) . ' ' . escapeshellarg($gate);
$processes = [];
for ($i = 0; $i < 2; $i++) {
    $pipes = [];
    $process = proc_open($command, [0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']], $pipes);
    if (!is_resource($process)) throw new RuntimeException('Não foi possível iniciar processo concorrente.');
    fclose($pipes[0]);
    $processes[] = [$process,$pipes];
}
touch($gate);
$results = [];
foreach ($processes as [$process,$pipes]) {
    $stdout = stream_get_contents($pipes[1]); fclose($pipes[1]);
    $stderr = stream_get_contents($pipes[2]); fclose($pipes[2]);
    $status = proc_close($process);
    if ($status !== 0) throw new RuntimeException('Worker concorrente falhou: ' . $stderr . $stdout);
    $results[] = trim($stdout);
}
@unlink($gate);
$successes = count(array_filter($results, static fn(string $v): bool => str_starts_with($v, 'SUCCESS:')));
$rejected = count(array_filter($results, static fn(string $v): bool => $v === 'REJECTED'));
$q = $pdo->prepare('SELECT COUNT(*) FROM checkins WHERE aluno_id = ? AND data_local = ?');
$q->execute([$studentId, '2026-11-22']);
$count = (int)$q->fetchColumn();
if ($successes !== 1 || $rejected !== 1 || $count !== 1) {
    throw new RuntimeException('Concorrência violou unicidade diária: ' . json_encode($results) . '; linhas=' . $count);
}
echo "Concorrência: exatamente um check-in aceito e outro rejeitado.\n";
