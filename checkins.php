<?php
require_once __DIR__ . '/funcoes.php';
require_once __DIR__ . '/conexao.php';
$usuario = exigirAutenticacao($pdo);
exigirPermissao($usuario, 'attendance.view');
$fusoAcademia = new DateTimeZone('America/Sao_Paulo');
$fusoUtc = new DateTimeZone('UTC');
$agoraLocal = new DateTimeImmutable('now', $fusoAcademia);
$hoje = $agoraLocal->format('Y-m-d');
$inicioMes = $agoraLocal->modify('first day of this month')->format('Y-m-d');

function dataFiltroCheckin(string $value, DateTimeZone $timezone): ?string
{
    $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value, $timezone);
    $errors = DateTimeImmutable::getLastErrors();
    if (!$date instanceof DateTimeImmutable || $date->format('Y-m-d') !== $value
        || (is_array($errors) && ($errors['warning_count'] > 0 || $errors['error_count'] > 0))) return null;
    return $date->format('Y-m-d');
}
$fromInput = $_GET['de'] ?? $inicioMes;
$toInput = $_GET['ate'] ?? $hoje;
if (!is_string($fromInput) || !is_string($toInput)) { http_response_code(400); exit('Período inválido.'); }
$dataInicial = dataFiltroCheckin($fromInput, $fusoAcademia);
$dataFinal = dataFiltroCheckin($toInput, $fusoAcademia);
if ($dataInicial === null || $dataFinal === null || $dataInicial > $dataFinal) {
    http_response_code(400); exit('Informe um período válido, com data inicial anterior ou igual à final.');
}
$alunoFiltro = $_GET['aluno_id'] ?? '';
if (!is_string($alunoFiltro)) { http_response_code(400); exit('Filtro de aluno inválido.'); }
$alunoId = $alunoFiltro === '' ? null : validarId($alunoFiltro);
if ($alunoFiltro !== '' && $alunoId === false) { http_response_code(400); exit('Identificador de aluno inválido.'); }

$contagemHoje = $pdo->prepare('SELECT COUNT(*) FROM checkins WHERE data_local = :today');
$contagemHoje->execute(['today' => $hoje]); $totalHoje = (int) $contagemHoje->fetchColumn();
$contagemMes = $pdo->prepare('SELECT COUNT(*) FROM checkins WHERE data_local >= :month_start AND data_local <= :today');
$contagemMes->execute(['month_start' => $inicioMes, 'today' => $hoje]); $totalMes = (int) $contagemMes->fetchColumn();
$agoraUtc = $agoraLocal->setTimezone($fusoUtc)->format('Y-m-d H:i:s');
$alunosElegiveis = $pdo->prepare(
    'SELECT a.id, a.nome FROM alunos a WHERE a.ativo = 1
     AND (SELECT COUNT(*) FROM matriculas m WHERE m.aluno_id = a.id
          AND m.inicio_em <= :now_start AND m.fim_exclusivo_em > :now_end AND m.cancelada_em IS NULL) = 1
     AND NOT EXISTS (SELECT 1 FROM checkins c WHERE c.aluno_id = a.id AND c.data_local = :today)
     ORDER BY a.nome, a.id'
);
$alunosElegiveis->execute(['now_start' => $agoraUtc, 'now_end' => $agoraUtc, 'today' => $hoje]);
$opcoesAlunos = $alunosElegiveis->fetchAll(PDO::FETCH_ASSOC);
$conditions = ['c.data_local >= :date_from', 'c.data_local <= :date_to'];
$params = ['date_from' => $dataInicial, 'date_to' => $dataFinal];
if ($alunoId !== null) { $conditions[] = 'c.aluno_id = :student_id'; $params['student_id'] = (int) $alunoId; }
$history = $pdo->prepare(
    'SELECT c.id, c.aluno_id, c.matricula_id, c.data_local, c.registrado_em_utc,
            a.nome AS aluno_nome, u.nome AS responsavel_nome
     FROM checkins c INNER JOIN alunos a ON a.id = c.aluno_id
     INNER JOIN usuarios u ON u.id = c.usuario_id WHERE ' . implode(' AND ', $conditions) . '
     ORDER BY c.registrado_em_utc DESC, c.id DESC LIMIT 100'
);
$history->execute($params); $registros = $history->fetchAll(PDO::FETCH_ASSOC);
$mensagem = $_SESSION['mensagem'] ?? ''; unset($_SESSION['mensagem']);
?>
<!DOCTYPE html>
<html lang="pt-BR"><head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Frequência | FitControl</title>
<link rel="stylesheet" href="style.css"><link rel="stylesheet" href="auth.css"><link rel="stylesheet" href="attendance.css">
<?= renderizarMonitorSessao() ?>
</head><body>
<main class="settings-page attendance-page">
<a href="index.php">← Voltar aos alunos</a><h1>Frequência</h1>
<p class="settings-intro">Registre entradas e consulte o histórico de presença.</p>
<?php if ($mensagem !== '') { ?><p class="flash-message" role="status"><?= escapar($mensagem) ?></p><?php } ?>
<section class="attendance-summary" aria-label="Indicadores de frequência">
<article class="attendance-stat"><span>Check-ins hoje</span><strong><?= $totalHoje ?></strong></article>
<article class="attendance-stat"><span>Check-ins neste mês</span><strong><?= $totalMes ?></strong></article>
</section>
<?php if (usuarioTemPermissao($usuario, 'attendance.register')) { ?>
<section class="settings-card account-card" aria-labelledby="attendance-register-title">
<h2 id="attendance-register-title">Registrar entrada</h2>
<p>Somente alunos ativos com exatamente uma matrícula vigente podem registrar presença.</p>
<?php if ($opcoesAlunos === []) { ?><p role="status">Nenhum aluno elegível para check-in neste momento.</p><?php } else { ?>
<form action="registrar-checkin.php" method="post" class="attendance-form">
<input type="hidden" name="token" value="<?= escapar($_SESSION['token']) ?>">
<label for="checkin-aluno">Aluno</label><select id="checkin-aluno" name="aluno_id" required>
<option value="">Selecione um aluno</option>
<?php foreach ($opcoesAlunos as $opcao) { ?><option value="<?= (int) $opcao['id'] ?>"><?= escapar($opcao['nome']) ?> · #<?= (int) $opcao['id'] ?></option><?php } ?>
</select><button type="submit">Confirmar check-in</button></form>
<p class="field-hint">O horário é definido pelo servidor. Cada aluno pode registrar uma entrada por dia.</p>
<?php } ?></section><?php } ?>
<section class="settings-card account-card" aria-labelledby="attendance-history-title">
<h2 id="attendance-history-title">Histórico de presenças</h2>
<form method="get" action="checkins.php" class="attendance-filter-form">
<div><label for="checkin-de">De</label><input id="checkin-de" type="date" name="de" value="<?= escapar($dataInicial) ?>" required></div>
<div><label for="checkin-ate">Até</label><input id="checkin-ate" type="date" name="ate" value="<?= escapar($dataFinal) ?>" required></div>
<div><label for="checkin-filtro-aluno">Aluno</label><select id="checkin-filtro-aluno" name="aluno_id"><option value="">Todos os alunos</option>
<?php $todosAlunos = $pdo->query('SELECT id, nome FROM alunos ORDER BY nome, id')->fetchAll(PDO::FETCH_ASSOC);
foreach ($todosAlunos as $aluno) { ?><option value="<?= (int) $aluno['id'] ?>" <?= $alunoId === (int) $aluno['id'] ? 'selected' : '' ?>><?= escapar($aluno['nome']) ?></option><?php } ?>
</select></div><div class="attendance-filter-actions"><button type="submit">Aplicar filtros</button><a href="checkins.php">Limpar</a></div>
</form>
<?php if ($registros === []) { ?><p role="status">Nenhum check-in encontrado no período selecionado.</p><?php } else { ?>
<p class="field-hint">Em telas estreitas, deslize a tabela horizontalmente para consultar todas as colunas.</p>
<div class="attendance-table-wrap" tabindex="0" role="region" aria-label="Histórico de check-ins. Use as setas esquerda e direita para rolar horizontalmente."><table>
<thead><tr><th>Data</th><th>Horário</th><th>Aluno</th><th>Matrícula</th><th>Registrado por</th></tr></thead><tbody>
<?php foreach ($registros as $registro) { $instanteLocal = (new DateTimeImmutable($registro['registrado_em_utc'], $fusoUtc))->setTimezone($fusoAcademia); ?>
<tr><td><?= escapar((new DateTimeImmutable($registro['data_local'], $fusoAcademia))->format('d/m/Y')) ?></td>
<td><?= escapar($instanteLocal->format('H:i:s')) ?></td>
<td><a href="detalhes-aluno.php?id=<?= (int) $registro['aluno_id'] ?>"><?= escapar($registro['aluno_nome']) ?></a></td>
<td>#<?= (int) $registro['matricula_id'] ?></td><td><?= escapar($registro['responsavel_nome']) ?></td></tr>
<?php } ?></tbody></table></div><p class="field-hint">Exibindo até 100 registros, do mais recente para o mais antigo.</p><?php } ?>
</section></main>
<script>
document.querySelectorAll('.attendance-table-wrap[role="region"]').forEach((region) => {
    region.addEventListener('keydown', (event) => {
        if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
        event.preventDefault();
        const direction = event.key === 'ArrowRight' ? 1 : -1;
        region.scrollBy({ left: direction * 80, behavior: 'auto' });
    });
});
</script>
</body></html>
