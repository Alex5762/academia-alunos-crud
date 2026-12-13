<?php
declare(strict_types=1);

namespace FitControl\\Security;

use DomainException;
use LogicException;
use PDO;

require_once __DIR__ . '/AccessControl.php';

/**
 * Revalida a autorização dentro da transação de domínio.
 *
 * Compartilha o lock global e a ordem crescente de IDs usados pela
 * administração de contas, impedindo que uma requisição mantenha privilégios
 * revogados enquanto aguardava um bloqueio.
 */
final class TransactionalAuthorizationGuard
{
    private function __construct()
    {
    }

    public static function assertPermission(PDO $pdo, int $actorUserId, string $permission): void
    {
        if ($actorUserId < 1 || trim($permission) === '') {
            throw new DomainException('Ator ou permissão inválidos.');
        }

        if (!$pdo->inTransaction()) {
            throw new LogicException('A autorização transacional exige uma transação ativa.');
        }

        $accounts = $pdo->query(
            'SELECT id, ativo, perfil, deve_trocar_senha
             FROM usuarios
             ORDER BY id
             FOR UPDATE'
        )->fetchAll(PDO::FETCH_ASSOC);

        foreach ($accounts as $account) {
            if ((int) $account['id'] !== $actorUserId) {
                continue;
            }

            if (
                (int) $account['ativo'] !== 1
                || (int) $account['deve_trocar_senha'] !== 0
                || !AccessControl::allows((string) $account['perfil'], $permission)
            ) {
                throw new DomainException('Sua autorização para esta operação não está mais válida.');
            }

            return;
        }

        throw new DomainException('Sua conta não está mais disponível para esta operação.');
    }
}
