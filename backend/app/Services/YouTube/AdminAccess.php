<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

use PDO;

final class AdminAccess {
    /** Revalidate DB role/status: a stale browser session does not retain privileges. */
    public static function scope(PDO $db, array $session, bool $mutation, ?string $csrf): ?int {
        if (!isset($session['user']['id'])) throw new YouTubeException('UNAUTHENTICATED', 401);
        $s = $db->prepare('SELECT id,tenant_id,role,status FROM users WHERE id=?');
        $s->execute([(int)$session['user']['id']]); $user = $s->fetch(PDO::FETCH_ASSOC);
        if (!$user || $user['status'] !== 'active' || !in_array($user['role'], ['super_admin','tenant_admin'], true)) throw new YouTubeException('FORBIDDEN', 403);
        if ($mutation && (!is_string($csrf) || $csrf === '' || empty($session['_csrf']) || !hash_equals($session['_csrf'], $csrf))) throw new YouTubeException('CSRF_INVALID', 403);
        return $user['role'] === 'super_admin' ? null : (int)$user['tenant_id'];
    }
}
