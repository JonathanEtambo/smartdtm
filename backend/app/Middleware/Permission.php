<?php
declare(strict_types=1);
namespace Chbp\Middleware;
use Chbp\Support\Response;

final class Permission {
    private const GRANTS = [
        'super_admin'=>['*'], 'tenant_admin'=>['dashboard.view','channels.manage','programs.manage','replays.manage','news.manage','categories.manage','users.manage','settings.manage','audit.view','client.content','client.private','app_releases.manage'],
        'editor'=>['dashboard.view','replays.manage','news.manage','translations.manage','client.content'],
        'scheduler'=>['dashboard.view','programs.manage'], 'viewer'=>['dashboard.view'],
    ];
    public static function allows(string $permission): bool { $role=$_SESSION['user']['role']??''; $grants=self::GRANTS[$role]??[]; return in_array('*',$grants,true)||in_array($permission,$grants,true); }
    public static function enforce(string $permission): void { if (!isset($_SESSION['user'])) { header('Location: /admin/login'); exit; } if (!self::allows($permission)) Response::view('errors/403',[],403); }
    public static function tenantId(): int { if (!isset($_SESSION['user']['tenant_id'])) throw new \RuntimeException('UNAUTHENTICATED'); return (int)$_SESSION['user']['tenant_id']; }
}
