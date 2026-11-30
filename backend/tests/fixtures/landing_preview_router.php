<?php
declare(strict_types=1);

$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
if ($path !== '/') return false;

defined('CHBP_BRAND_LOGO') || define('CHBP_BRAND_LOGO', '/assets/branding/smartdtm_logo.png');
defined('CHBP_ASSET_VERSION') || define('CHBP_ASSET_VERSION', 'local-preview');
$home = [
    'configured' => true,
    'church' => ['name' => 'Église DTM'],
    'contact' => [],
    'announcements' => [],
    'programs' => [],
    'live' => [],
    'upcoming_live' => [],
    'replays' => [],
    'playlists' => [],
    'errors' => [],
];
if (($_GET['fixture'] ?? '') === 'populated') {
    $home['contact'] = ['address' => 'Adresse de test locale', 'email' => 'test@example.test'];
    $home['announcements'] = [
        ['title' => 'Annonce de test A', 'description' => 'Contenu de test local.', 'category' => 'Test', 'image_url' => '/assets/branding/smartdtm_logo.png'],
        ['title' => 'Annonce de test B', 'description' => 'Contenu de test local.', 'category' => 'Test', 'image_url' => '/assets/branding/smartdtm_logo.png'],
        ['title' => 'Annonce de test C', 'description' => 'Contenu de test local.', 'category' => 'Test', 'image_url' => '/assets/branding/smartdtm_logo.png'],
    ];
    $home['replays'] = [['id' => 42, 'title' => 'Vidéo de test locale', 'thumbnail_url' => '/assets/branding/smartdtm_logo.png']];
    $home['playlists'] = [['id' => 43, 'title' => 'Playlist de test locale', 'video_count' => 1]];
}
require dirname(__DIR__, 2) . '/app/Views/public/home.php';
