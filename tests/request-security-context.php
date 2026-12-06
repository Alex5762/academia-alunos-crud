<?php
declare(strict_types=1);

use FitControl\Security\RequestSecurityContext;

require_once dirname(__DIR__) . '/src/Security/RequestSecurityContext.php';

function assertHttpsDetection(string $case, bool $expected, array $server, ?string $trustedProxyIps = null): void
{
    $actual = RequestSecurityContext::isHttps($server, $trustedProxyIps);

    if ($actual !== $expected) {
        throw new RuntimeException(
            $case . ': esperado ' . ($expected ? 'HTTPS' : 'HTTP') .
            ', recebido ' . ($actual ? 'HTTPS' : 'HTTP') . '.'
        );
    }
}

assertHttpsDetection('Apache HTTPS', true, ['HTTPS' => 'on']);
assertHttpsDetection('FastCGI HTTPS', true, ['HTTPS' => '1']);
assertHttpsDetection('HTTPS explícito', true, ['HTTPS' => 'https']);
assertHttpsDetection('XAMPP HTTP local', false, ['HTTPS' => 'off']);
assertHttpsDetection('valor HTTPS desconhecido', false, ['HTTPS' => 'false']);

assertHttpsDetection(
    'cabeçalho encaminhado por origem não confiável',
    false,
    ['HTTPS' => 'off', 'REMOTE_ADDR' => '203.0.113.20', 'HTTP_X_FORWARDED_PROTO' => 'https'],
    '10.0.0.10'
);
assertHttpsDetection(
    'proxy confiável HTTPS',
    true,
    ['HTTPS' => 'off', 'REMOTE_ADDR' => '10.0.0.10', 'HTTP_X_FORWARDED_PROTO' => 'https'],
    '10.0.0.10'
);
assertHttpsDetection(
    'lista de proxies confiáveis',
    true,
    ['REMOTE_ADDR' => '10.0.0.11', 'HTTP_X_FORWARDED_PROTO' => 'HTTPS'],
    '10.0.0.10, 10.0.0.11'
);
assertHttpsDetection(
    'proxy confiável em HTTP',
    false,
    ['REMOTE_ADDR' => '10.0.0.10', 'HTTP_X_FORWARDED_PROTO' => 'http'],
    '10.0.0.10'
);
assertHttpsDetection(
    'proxy não listado',
    false,
    ['REMOTE_ADDR' => '10.0.0.12', 'HTTP_X_FORWARDED_PROTO' => 'https'],
    '10.0.0.10, 10.0.0.11'
);
assertHttpsDetection(
    'protocolo ambíguo não aceito',
    false,
    ['REMOTE_ADDR' => '10.0.0.10', 'HTTP_X_FORWARDED_PROTO' => 'https, http'],
    '10.0.0.10'
);
assertHttpsDetection(
    'endereço de origem inválido',
    false,
    ['REMOTE_ADDR' => 'not-an-ip', 'HTTP_X_FORWARDED_PROTO' => 'https'],
    '10.0.0.10'
);
assertHttpsDetection(
    'lista de confiança inválida',
    false,
    ['REMOTE_ADDR' => '10.0.0.10', 'HTTP_X_FORWARDED_PROTO' => 'https'],
    '*'
);

echo "Contexto HTTPS e confiança de proxy: todos os casos passaram.\n";
