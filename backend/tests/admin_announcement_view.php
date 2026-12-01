<?php
declare(strict_types=1);
if (PHP_SAPI !== 'cli') exit(1);
require dirname(__DIR__).'/bootstrap/autoload.php';
define('CHBP_BRAND_LOGO', '/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION', 'test');
$_SERVER['REQUEST_URI'] = '/admin/client/announcements';
$_SESSION = ['user' => ['id' => 1, 'tenant_id' => 1, 'role' => 'tenant_admin', 'email' => 'admin@example.test']];
$section = 'announcements';
$item = null;
$items = [];
ob_start();
require dirname(__DIR__).'/app/Views/admin/client/index.php';
$html = (string)ob_get_clean();
foreach (['announcement-editor.css', 'name="title"', 'name="description"', 'name="image"',
    'name="image_url"', 'name="starts_at"', 'name="ends_at"', 'name="status"',
    'name="display_order"', 'name="action_url"', 'Enregistrer l’annonce'] as $expected) {
    if (!str_contains($html, $expected)) throw new RuntimeException('Missing announcement field: '.$expected);
}
if (isset($argv[1]) && $argv[1] === '--html') {
    $assets = dirname(__DIR__).'/public/assets/';
    foreach (['admin', 'announcement-editor'] as $name) {
        $html = str_replace('<link rel="stylesheet" href="/assets/'.$name.'.css?v=test">',
            '<style>'.file_get_contents($assets.$name.'.css').'</style>', $html);
    }
    $html = str_replace(CHBP_BRAND_LOGO,
        'file:///'.str_replace('\\', '/', $assets.'branding/smartdtm_logo.png'), $html);
    echo $html;
} else echo "PASS announcement editor fields and responsive stylesheet\n";
