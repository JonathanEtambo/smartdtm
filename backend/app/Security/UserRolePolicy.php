<?php
declare(strict_types=1);
namespace Chbp\Security;

final class UserRolePolicy {
    public static function allows(string $actorRole, ?string $currentRole, ?string $requestedRole): bool {
        $roles = ['super_admin','tenant_admin','editor','scheduler','viewer'];
        if ($requestedRole !== null && !in_array($requestedRole, $roles, true)) return false;
        if ($actorRole === 'super_admin') return true;
        return $actorRole === 'tenant_admin' && $currentRole !== 'super_admin' && $requestedRole !== 'super_admin';
    }
}
