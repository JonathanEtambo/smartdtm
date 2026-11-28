<?php
declare(strict_types=1);
namespace Chbp\Security;

final class Csrf {
    public static function token(): string { return $_SESSION['_csrf'] ??= bin2hex(random_bytes(32)); }
    public static function field(): string { return '<input type="hidden" name="_csrf" value="' . htmlspecialchars(self::token(), ENT_QUOTES, 'UTF-8') . '">'; }
    public static function verify(?string $token): bool { return is_string($token) && $token !== '' && !empty($_SESSION['_csrf']) && hash_equals($_SESSION['_csrf'], $token); }
    public static function enforce(): void { if (!self::verify($_POST['_csrf'] ?? ($_SERVER['HTTP_X_CSRF_TOKEN'] ?? null))) throw new \RuntimeException('CSRF_INVALID'); }
}
