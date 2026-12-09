<?php
declare(strict_types=1);
require_once __DIR__ . '/funcoes.php';
require_once __DIR__ . '/conexao.php';
require_once __DIR__ . '/src/Domain/Finance/FinanceService.php';
use FitControl\Domain\Finance\FinanceService;
if(($_SERVER['REQUEST_METHOD']??'GET')!=='POST'){http_response_code(405);header('Allow: POST');exit('Método não permitido.');}
$usuario=exigirAutenticacao($pdo); exigirPermissao($usuario,'finance.register_payment'); validarToken();
$chargeId=validarId($_POST['cobranca_id']??''); $amount=$_POST['valor']??''; $method=$_POST['forma_pagamento']??'';
$date=$_POST['data_pagamento']??''; $key=$_POST['chave_idempotencia']??''; $observation=$_POST['observacao']??null;
try{
 if($chargeId===false) throw new InvalidArgumentException('Identificador de cobrança inválido.');
 if (!is_string($amount)) throw new InvalidArgumentException('Informe um valor monetário válido.');
 $amount = str_replace(',', '.', trim($amount));
 if (preg_match('/^(?:0|[1-9]\d{0,7})(?:\.\d{1,2})?$/D', $amount) !== 1) throw new InvalidArgumentException('Informe um valor positivo com até duas casas decimais.');
 if (!str_contains($amount, '.')) $amount .= '.00';
 else [$whole, $fraction] = array_pad(explode('.', $amount, 2), 2, '');
 if (isset($whole)) $amount = $whole . '.' . str_pad($fraction, 2, '0');
 if(!is_string($method)||!is_string($date)||!is_string($key)||($observation!==null&&!is_string($observation))) throw new InvalidArgumentException('Os dados do pagamento são inválidos.');
 $service=new FinanceService($pdo,static fn():DateTimeImmutable=>new DateTimeImmutable('now',new DateTimeZone('America/Sao_Paulo')));
 $paymentId=$service->registerPayment((int)$chargeId,(int)$usuario['id'],$amount,$method,$date,$key,$observation);
 $_SESSION['mensagem']='Pagamento #'.$paymentId.' registrado com sucesso.'; $_SESSION['tipo_mensagem']='success';
}catch(DomainException|InvalidArgumentException $e){$_SESSION['mensagem']=$e->getMessage();$_SESSION['tipo_mensagem']='error';}
catch(Throwable $e){error_log($e->getMessage());http_response_code(500);exit('Não foi possível registrar o pagamento. Consulte o log do servidor.');}
header('Location: financeiro.php',true,303);exit;
