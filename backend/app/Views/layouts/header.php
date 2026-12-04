<?php
declare(strict_types=1);

use Chbp\Security\Csrf;
use Chbp\Middleware\Permission;

$title = $title ?? 'CHBP Admin';
$currentPath = parse_url($_SERVER['REQUEST_URI'] ?? '/admin', PHP_URL_PATH) ?: '/admin';
$email = (string) ($_SESSION['user']['email'] ?? 'Administrateur');
$initial = function_exists('mb_substr') ? mb_strtoupper(mb_substr($email, 0, 1)) : strtoupper(substr($email, 0, 1));
$menu = [
    ['Tableau de bord', '/admin', 'dashboard.view', 'Accueil'],
    ['Vidéos', '/admin/replays', 'replays.manage', 'Contenus'],
    ['Playlists vidéo', '/admin/vod-playlists', 'replays.manage', 'Contenus'],
    ['Annonces', '/admin/client/announcements', 'client.content', 'Contenus'],
    ['Membres My DTM', '/admin/client/thought-auth', 'client.private', 'Communauté'],
    ['Directs', '/admin/youtube', 'channels.manage', 'Diffusions'],
    ['Programmations', '/admin/programs', 'programs.manage', 'Diffusions'],
    ['Demandes de prière', '/admin/client/prayers', 'client.private', 'Communauté'],
    ['Administrateurs', '/admin/users', 'users.manage', 'Administration'],
    ['Paramètres de l’église', '/admin/settings', 'settings.manage', 'Administration'],
    ['Applications & Versions', '/admin/app-releases', 'app_releases.manage', 'Administration'],
    ['Journaux', '/admin/audit', 'audit.view', 'Administration'],
];
?>
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
    <meta name="theme-color" content="#071426">
    <title><?= htmlspecialchars($title, ENT_QUOTES, 'UTF-8') ?></title>
    <link rel="icon" type="image/png" href="<?= htmlspecialchars(CHBP_BRAND_LOGO, ENT_QUOTES, 'UTF-8') ?>">
    <link rel="stylesheet" href="/assets/admin.css?v=<?= rawurlencode(CHBP_ASSET_VERSION) ?>">
    <?php if(isset($extraStylesheet)): ?><link rel="stylesheet" href="<?= htmlspecialchars($extraStylesheet, ENT_QUOTES, 'UTF-8') ?>?v=<?= rawurlencode(CHBP_ASSET_VERSION) ?>"><?php endif; ?>
</head>
<body>
<header class="top">
    <button class="menu" type="button" aria-label="Ouvrir le menu" aria-expanded="false">☰</button>
    <a class="brand-lockup" href="/admin">
        <span class="brand-mark"><img src="<?= htmlspecialchars(CHBP_BRAND_LOGO, ENT_QUOTES, 'UTF-8') ?>" alt="Logo SmartDTM"></span>
        <span class="brand-copy"><strong>SmartDTM</strong><small>Administration</small></span>
    </a>
    <div class="user-chip" title="<?= htmlspecialchars($email, ENT_QUOTES, 'UTF-8') ?>">
        <span class="user-avatar"><?= htmlspecialchars($initial, ENT_QUOTES, 'UTF-8') ?></span>
        <span><?= htmlspecialchars($email, ENT_QUOTES, 'UTF-8') ?></span>
    </div>
</header>
<aside aria-label="Navigation principale">
    <nav>
        <?php $lastGroup='';foreach ($menu as [$label, $url, $permission, $group]): if (!Permission::allows($permission)) continue;
            $active = $url === '/admin' ? $currentPath === '/admin' : str_starts_with($currentPath, $url); ?>
            <?php if($group!==$lastGroup):$lastGroup=$group;?><p class="nav-group"><?=htmlspecialchars($group,ENT_QUOTES,'UTF-8')?></p><?php endif;?>
            <a class="<?= $active ? 'active' : '' ?>" href="<?= $url ?>" <?= $active ? 'aria-current="page"' : '' ?>><?= htmlspecialchars($label, ENT_QUOTES, 'UTF-8') ?></a>
        <?php endforeach; ?>
    </nav>
    <form method="post" action="/admin/logout"><?= Csrf::field() ?><button>Déconnexion</button></form>
</aside>
<button class="nav-scrim" type="button" aria-label="Fermer le menu"></button>
<main>
