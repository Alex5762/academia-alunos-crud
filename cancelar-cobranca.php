<?php
declare(strict_types=1);
require_once __DIR__ . '/funcoes.php';
require_once __DIR__ . '/conexao.php';
require_once __DIR__ . '/src/Domain/Finance/FinanceService.php';
use FitControl\Domain\Finance\FinanceService;
if(($_SERVER['REQUEST_METHOD']??'GET')!=='POST'){http_response_code(405);header('Allow: POST');exit('Método não permitido.');}
$usuario=exigirAutenticacao($pdo); exigirPermissao($usuario,'finance.cancel_charge'); validarToken();
$chargeId=validarId($_POST['cobranca_id']??''); $reason=$_POST['motivo']??'';
try{
 if($chargeId===false||!is_string($reason)) throw new InvalidArgumentException('Os dados de cancelamento são inválidos.');
 $service=new FinanceService($pdo,static fn():DateTimeImmutable=>new DateTimeImmutable('now',new DateTimeZone('America/Sao_Paulo')));
 $service->cancelUnpaidCharge((int)$chargeId,(int)$usuario['id'],$reason);
 $_SESSION['mensagem']='Cobrança cancelada com sucesso.'; $_SESSION['tipo_mensagem']='success';
}catch(DomainException|InvalidArgumentException $e){$_SESSION['mensagem']=$e->getMessage();$_SESSION['tipo_mensagem']='error';}
catch(Throwable $e){error_log($e->getMessage());http_response_code(500);exit('Não foi possível cancelar a cobrança. Consulte o log do servidor.');}
header('Location: financeiro.php',true,303);exit;
