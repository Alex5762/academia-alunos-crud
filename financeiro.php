<?php
declare(strict_types=1);
require_once __DIR__ . '/funcoes.php';
require_once __DIR__ . '/conexao.php';
require_once __DIR__ . '/src/Domain/Finance/FinanceDashboardStatus.php';
require_once __DIR__ . '/src/Domain/Finance/FinanceMoneyFormatter.php';
require_once __DIR__ . '/src/Domain/Finance/FinancePaymentHistoryQuery.php';
require_once __DIR__ . '/src/Domain/Reports/ReportPeriod.php';
require_once __DIR__ . '/src/Domain/Reports/FinanceReportQuery.php';

use FitControl\Domain\Finance\FinanceDashboardStatus;
use FitControl\Domain\Finance\FinanceMoneyFormatter;
use FitControl\Domain\Finance\FinancePaymentHistoryQuery;
use FitControl\Domain\Reports\FinanceReportQuery;
use FitControl\Domain\Reports\ReportPeriod;

$usuario = exigirAutenticacao($pdo);
exigirPermissao($usuario, 'finance.view');
$agora = new DateTimeImmutable('now', new DateTimeZone(ReportPeriod::ACADEMY_TIMEZONE));
$erroPeriodo = '';
try {
    $periodo = ReportPeriod::fromInput($_GET['inicio'] ?? null, $_GET['fim'] ?? null, $agora);
} catch (InvalidArgumentException | OutOfRangeException $exception) {
    http_response_code(422);
    $erroPeriodo = $exception->getMessage();
    $periodo = ReportPeriod::fromInput(null, null, $agora);
}
$resumo = (new FinanceReportQuery($pdo))->forPeriod($periodo);
$query = $pdo->prepare(
    'SELECT c.id AS cobranca_id, c.matricula_id, c.valor_total, c.data_vencimento,
            c.cancelada_em_utc, c.motivo_cancelamento, m.cancelada_em AS matricula_cancelada_em,
            m.aluno_id, a.nome AS aluno_nome, COALESCE(SUM(p.valor),0.00) AS valor_pago,
            COUNT(p.id) AS quantidade_pagamentos
     FROM cobrancas c INNER JOIN matriculas m ON m.id=c.matricula_id
     INNER JOIN alunos a ON a.id=m.aluno_id LEFT JOIN pagamentos p ON p.cobranca_id=c.id
     WHERE c.data_vencimento BETWEEN :inicio AND :fim
     GROUP BY c.id,c.matricula_id,c.valor_total,c.data_vencimento,c.cancelada_em_utc,
              c.motivo_cancelamento,m.cancelada_em,m.aluno_id,a.nome
     ORDER BY c.data_vencimento DESC,c.id DESC'
);
$query->execute(['inicio'=>$periodo->getStartDateString(),'fim'=>$periodo->getEndDateString()]);
$cobrancas=$query->fetchAll(PDO::FETCH_ASSOC);
$historicos=FinancePaymentHistoryQuery::forCharges($pdo,array_map(static fn($c)=>(int)$c['cobranca_id'],$cobrancas));
$mensagem=$_SESSION['mensagem']??'';
$tipo=$_SESSION['tipo_mensagem']??'success';
unset($_SESSION['mensagem'],$_SESSION['tipo_mensagem']);
function fesc($v): string { return htmlspecialchars((string)$v,ENT_QUOTES,'UTF-8'); }
function fmoney(string|int|null $v): string { return FinanceMoneyFormatter::formatDecimal($v); }
function fdate(string $v): string {
    $d=DateTimeImmutable::createFromFormat('!Y-m-d',$v,new DateTimeZone('UTC'));
    return $d instanceof DateTimeImmutable ? $d->format('d/m/Y') : $v;
}
?>
<!DOCTYPE html><html lang="pt-BR"><head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1.0">
<meta name="description" content="Acompanhe cobranças, pagamentos e saldos do FitControl.">
<title>Financeiro | FitControl</title>
<link rel="stylesheet" href="style.css"><link rel="stylesheet" href="auth.css"><link rel="stylesheet" href="finance.css">
<?= renderizarMonitorSessao() ?></head><body class="settings-body">
<main class="settings-page finance-page">
<a class="settings-back" href="index.php">← Voltar ao painel</a><span class="eyebrow">GESTÃO FINANCEIRA</span>
<h1>Financeiro</h1><p class="settings-intro">Acompanhe cobranças e lançamentos. Pagamentos confirmados são históricos e não podem ser editados ou excluídos.</p>
<?php if($mensagem!==''){ ?><div class="flash-message <?= $tipo==='error'?'finance-flash-error':'' ?>" role="<?= $tipo==='error'?'alert':'status' ?>"><?= fesc($mensagem) ?></div><?php } ?>
<?php if($erroPeriodo!==''){ ?><div class="flash-message finance-flash-error" role="alert"><?= fesc($erroPeriodo) ?> Exibindo o período padrão.</div><?php } ?>
<section class="finance-filter-card"><h2>Período de consulta</h2>
<form method="get" action="financeiro.php" class="finance-filter-form">
<div><label for="inicio">Data inicial</label><input type="date" id="inicio" name="inicio" value="<?= fesc($periodo->getStartDateString()) ?>" required></div>
<div><label for="fim">Data final</label><input type="date" id="fim" name="fim" value="<?= fesc($periodo->getEndDateString()) ?>" required></div>
<button class="button button-primary" type="submit">Aplicar período</button></form>
<p class="field-hint">Período limitado a 365 dias. Recebimentos consideram a data do pagamento.</p></section>
<section class="finance-summary" aria-label="Resumo financeiro">
<article class="finance-stat"><span>Recebido no período</span><strong><?= fmoney($resumo['fn01_received_decimal']) ?></strong><small><?= (int)$resumo['fn02_payment_count'] ?> pagamento(s)</small></article>
<article class="finance-stat"><span>Saldo cobrável total</span><strong><?= FinanceMoneyFormatter::formatCents($resumo['fn05_collectible_balance_cents']) ?></strong><small>Contratos ativos</small></article>
<article class="finance-stat"><span>Saldo em revisão</span><strong><?= FinanceMoneyFormatter::formatCents($resumo['fn06_review_balance_cents']) ?></strong><small>Matrículas canceladas com saldo</small></article>
</section>
<section class="finance-panel"><h2>Recebimentos por forma de pagamento</h2>
<?php if($resumo['fn03_by_method']===[]){ ?><p class="finance-empty">Nenhum pagamento registrado no período.</p><?php } else { ?>
<div class="finance-table-wrap" tabindex="0" aria-label="Recebimentos por forma"><table><thead><tr><th>Forma</th><th>Quantidade</th><th>Total recebido</th></tr></thead><tbody>
<?php foreach($resumo['fn03_by_method'] as $m){ ?><tr><td><?= fesc($m['method']) ?></td><td><?= (int)$m['payment_count'] ?></td><td><?= fmoney($m['received_decimal']) ?></td></tr><?php } ?>
</tbody></table></div><?php } ?></section>
<section class="finance-panel"><div class="finance-panel-heading"><div><h2>Cobranças</h2><p>Vencimento de <?= fdate($periodo->getStartDateString()) ?> até <?= fdate($periodo->getEndDateString()) ?>.</p></div><span class="finance-count"><?= count($cobrancas) ?> registro(s)</span></div>
<?php if($cobrancas===[]){ ?><p class="finance-empty">Nenhuma cobrança encontrada. Novas cobranças são criadas junto com novas matrículas.</p><?php } else { ?><div class="finance-charge-list">
<?php foreach($cobrancas as $c){
$id=(int)$c['cobranca_id']; $saldo=FinanceDashboardStatus::balanceCents($c);
[$rotulo,$classe]=FinanceDashboardStatus::status($c,$agora->format('Y-m-d'));
$history=$historicos[$id]??[];
$canPay=usuarioTemPermissao($usuario,'finance.register_payment') && $c['cancelada_em_utc']===null && $c['matricula_cancelada_em']===null && $saldo>0;
$canCancel=usuarioTemPermissao($usuario,'finance.cancel_charge') && $c['cancelada_em_utc']===null && $c['matricula_cancelada_em']!==null && (int)$c['quantidade_pagamentos']===0;
?>
<article class="finance-charge"><div class="finance-charge-heading"><div><span class="finance-charge-id">Cobrança #<?= $id ?> · Matrícula #<?= (int)$c['matricula_id'] ?></span><h3><?= fesc($c['aluno_nome']) ?></h3><p>Vencimento: <?= fdate((string)$c['data_vencimento']) ?></p></div><span class="finance-status <?= fesc($classe) ?>"><?= fesc($rotulo) ?></span></div>
<dl class="finance-values"><div><dt>Valor</dt><dd><?= fmoney((string)$c['valor_total']) ?></dd></div><div><dt>Pago</dt><dd><?= fmoney((string)$c['valor_pago']) ?></dd></div><div><dt>Saldo</dt><dd><?= FinanceMoneyFormatter::formatCents($saldo) ?></dd></div></dl>
<?php if($history!==[]){ ?><details class="finance-history"><summary>Histórico de pagamentos (<?= count($history) ?>)</summary><div class="finance-table-wrap" tabindex="0"><table><thead><tr><th>Data</th><th>Valor</th><th>Forma</th><th>Responsável</th><th>Observação</th></tr></thead><tbody>
<?php foreach($history as $p){ ?><tr><td><?= fdate((string)$p['data_pagamento']) ?></td><td><?= fmoney((string)$p['valor']) ?></td><td><?= fesc($p['forma_pagamento']) ?></td><td><?= fesc($p['responsavel_nome']) ?></td><td><?= fesc($p['observacao']??'—') ?></td></tr><?php } ?>
</tbody></table></div></details><?php } ?>
<?php if($canPay){ ?><details class="finance-action"><summary>Registrar pagamento</summary><form action="registrar-pagamento.php" method="post" class="finance-payment-form">
<input type="hidden" name="token" value="<?= fesc($_SESSION['token']) ?>"><input type="hidden" name="cobranca_id" value="<?= $id ?>"><input type="hidden" name="chave_idempotencia" value="<?= bin2hex(random_bytes(16)) ?>">
<div><label for="valor-<?= $id ?>">Valor (R$)</label><input id="valor-<?= $id ?>" name="valor" type="number" min="0.01" max="<?= fesc(FinanceMoneyFormatter::decimalFromCents($saldo)) ?>" step="0.01" required></div>
<div><label for="forma-<?= $id ?>">Forma</label><select id="forma-<?= $id ?>" name="forma_pagamento" required><option value="">Selecione</option><option value="PIX">PIX</option><option value="DINHEIRO">Dinheiro</option><option value="TRANSFERENCIA">Transferência</option><option value="CARTAO">Cartão</option><option value="OUTRO">Outro</option></select></div>
<div><label for="data-<?= $id ?>">Data</label><input id="data-<?= $id ?>" name="data_pagamento" type="date" max="<?= fesc($agora->format('Y-m-d')) ?>" value="<?= fesc($agora->format('Y-m-d')) ?>" required></div>
<div class="finance-form-wide"><label for="obs-<?= $id ?>">Observação / justificativa</label><input id="obs-<?= $id ?>" name="observacao" maxlength="255" placeholder="Obrigatória para lançamento retroativo"></div>
<button class="button button-primary" type="submit">Confirmar pagamento</button></form></details><?php } ?>
<?php if($canCancel){ ?><details class="finance-action"><summary>Cancelar cobrança sem pagamentos</summary><form action="cancelar-cobranca.php" method="post" class="finance-payment-form"><input type="hidden" name="token" value="<?= fesc($_SESSION['token']) ?>"><input type="hidden" name="cobranca_id" value="<?= $id ?>"><div class="finance-form-wide"><label for="motivo-<?= $id ?>">Motivo</label><input id="motivo-<?= $id ?>" name="motivo" maxlength="255" required></div><button class="button button-danger" type="submit">Cancelar cobrança</button></form></details><?php } ?>
</article><?php } ?></div><?php } ?></section>
<p class="finance-disclaimer">Esta etapa registra pagamentos manuais. Checkout, recorrência, estornos/devoluções e gateways externos permanecem fora deste fluxo.</p>
</main></body></html>
