<?php
declare(strict_types=1);
use FitControl\Domain\Attendance\AttendanceCheckinService;
require_once dirname(__DIR__) . '/src/Domain/Attendance/AttendanceCheckinService.php';
require_once dirname(__DIR__) . '/src/Security/AuditIntegrityChain.php';

function attendancePdo(): PDO {
    $dsn = sprintf('mysql:host=%s;port=%s;dbname=%s;charset=utf8mb4', getenv('DB_HOST') ?: '127.0.0.1', getenv('DB_PORT') ?: '3306', getenv('DB_NAME') ?: 'academia_alunos');
    return new PDO($dsn, getenv('DB_USER') ?: 'root', getenv('DB_PASSWORD') ?: '', [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC, PDO::ATTR_EMULATE_PREPARES => false]);
}
function attendanceAssert(bool $ok, string $message): void { if (!$ok) throw new RuntimeException($message); }
function attendanceReject(callable $fn, string $message): void { try { $fn(); } catch (DomainException) { return; } throw new RuntimeException($message); }
function utc(string $local): string { return (new DateTimeImmutable($local, new DateTimeZone('America/Sao_Paulo')))->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s'); }

$pdo = attendancePdo();
$actor = $pdo->prepare('INSERT INTO usuarios (nome,email,senha_hash,ativo) VALUES (:n,:e,:h,1)');
$actor->execute(['n'=>'Funcionário teste frequência','e'=>'attendance-'.bin2hex(random_bytes(8)).'@example.invalid','h'=>password_hash(bin2hex(random_bytes(16)), PASSWORD_DEFAULT)]);
$actorId = (int)$pdo->lastInsertId();
$student = $pdo->prepare('INSERT INTO alunos (nome,telefone,email,plano,ativo) VALUES (:n,:t,:e,:p,:a)');
$students=[];
foreach ([1,0,1,1,1,1,1,1,1] as $i=>$active) {
  $suffix=bin2hex(random_bytes(5));
  $student->execute(['n'=>'Attendance fixture '.$i,'t'=>'219'.str_pad((string)$i,8,'0',STR_PAD_LEFT),'e'=>'att-'.$suffix.'@example.invalid','p'=>'Teste','a'=>$active]);
  $students[]=(int)$pdo->lastInsertId();
}
$enroll=$pdo->prepare("INSERT INTO matriculas (aluno_id,plano_id,plano_nome_contratado,valor_contratado,duracao_contratada_valor,duracao_contratada_unidade,inicio_em,fim_exclusivo_em,dia_referencia_calendario,cancelada_em,origem) VALUES (:sid,NULL,'Plano teste',NULL,NULL,NULL,:ini,:fim,NULL,:cancel,'LEGADO')");
$rows=[
 [0,'2026-11-01','2026-12-01',null],[1,'2026-11-01','2026-12-01',null],
 [3,'2026-11-23','2026-12-23',null],[4,'2026-10-01','2026-11-22 09:00:00',null],
 [5,'2026-11-01','2026-12-01','2026-11-20 12:00:00'],[6,'2026-11-01','2026-12-01',null],
 [7,'2026-11-01','2026-12-01',null],[8,'2026-11-01','2026-12-01',null],[8,'2026-11-10','2026-12-10',null]
];
foreach($rows as [$i,$start,$end,$cancel]) $enroll->execute(['sid'=>$students[$i],'ini'=>utc($start),'fim'=>utc($end),'cancel'=>$cancel===null?null:utc($cancel)]);
$now=new DateTimeImmutable('2026-11-22 10:00:00',new DateTimeZone('America/Sao_Paulo'));
$service=new AttendanceCheckinService($pdo,static fn():DateTimeImmutable=>$now);
$id=$service->register($students[0],$actorId);
$q=$pdo->prepare('SELECT aluno_id,usuario_id,data_local,registrado_em_utc FROM checkins WHERE id=?');$q->execute([$id]);$record=$q->fetch();
attendanceAssert((int)$record['aluno_id']===$students[0] && (int)$record['usuario_id']===$actorId,'Vínculos do check-in incorretos.');
attendanceAssert($record['data_local']==='2026-11-22' && $record['registrado_em_utc']==='2026-11-22 13:00:00','Persistência local/UTC incorreta.');
attendanceReject(fn()=>$service->register($students[0],$actorId),'Duplicidade diária foi aceita.');
$next=new DateTimeImmutable('2026-11-23 08:15:00',new DateTimeZone('America/Sao_Paulo'));
$nextService=new AttendanceCheckinService($pdo,static fn():DateTimeImmutable=>$next);
$nextService->register($students[0],$actorId);
foreach([1,2,3,4,5,8] as $i) attendanceReject(fn()=>$service->register($students[$i],$actorId),'Elegibilidade incorreta para fixture '.$i);
attendanceReject(fn()=>$service->register(4294967295,$actorId),'Aluno inexistente aceito.');
$late=new DateTimeImmutable('2026-11-22 23:30:00',new DateTimeZone('America/Sao_Paulo'));
$lateService=new AttendanceCheckinService($pdo,static fn():DateTimeImmutable=>$late);
$lateId=$lateService->register($students[7],$actorId);
$q=$pdo->prepare('SELECT data_local,registrado_em_utc FROM checkins WHERE id=?');$q->execute([$lateId]);$lateRecord=$q->fetch();
attendanceAssert($lateRecord['data_local']==='2026-11-22' && $lateRecord['registrado_em_utc']==='2026-11-23 02:30:00','Virada de data local/UTC incorreta.');

$previous=(string)$pdo->query('SELECT ultimo_hash FROM auditoria_integridade_estado WHERE id=1')->fetchColumn();
$pdo->exec('SET @fitcontrol_audit_chain_write=1');
$pdo->exec("UPDATE auditoria_integridade_estado SET ultimo_hash='hash-invalido' WHERE id=1");
$pdo->exec('SET @fitcontrol_audit_chain_write=NULL');
try { $service->register($students[6],$actorId); throw new RuntimeException('A auditoria inválida não abortou o check-in.'); }
catch(RuntimeException $e) { attendanceAssert(str_contains($e->getMessage(),'Hash de integridade inválido.'),'Falha inesperada na simulação de rollback.'); }
finally { $pdo->exec('SET @fitcontrol_audit_chain_write=1');$restore=$pdo->prepare('UPDATE auditoria_integridade_estado SET ultimo_hash=? WHERE id=1');$restore->execute([$previous]);$pdo->exec('SET @fitcontrol_audit_chain_write=NULL'); }
$q=$pdo->prepare('SELECT COUNT(*) FROM checkins WHERE aluno_id=?');$q->execute([$students[6]]);
attendanceAssert((int)$q->fetchColumn()===0,'Check-in não foi revertido após falha da auditoria.');
$q=$pdo->prepare("SELECT COUNT(*) FROM auditoria WHERE usuario_id=? AND acao='checkin_registrado' AND entidade='checkins'");$q->execute([$actorId]);
attendanceAssert((int)$q->fetchColumn()===3,'Quantidade de eventos de auditoria incorreta.');
$integrity=\FitControl\Security\AuditIntegrityChain::verify($pdo);
attendanceAssert($integrity['ok'],'A cadeia de auditoria não permaneceu íntegra.');
echo "Bloco 04: elegibilidade, unicidade, UTC, rollback e auditoria aprovados.\n";
