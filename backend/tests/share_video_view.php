<?php
declare(strict_types=1);
define('CHBP_BRAND_LOGO', '/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION', 'test');

$video = [
    'id' => 9,
    'title' => 'Vidéo de test',
    'video_url' => 'https://live.fermekilo6.com/api/v1/media/replays/9/stream',
    'thumbnail_url' => '/assets/branding/smartdtm_logo.png',
    'download_allowed' => true,
];
$shareCode = str_repeat('a', 48);
$sharePage = true;
ob_start();
require dirname(__DIR__) . '/app/Views/public/share_video.php';
$shared = ob_get_clean();
if (!str_contains($shared, '<video id="video"')
    || !str_contains($shared, 'controlslist="nodownload"')
    || !str_contains($shared, '/api/v1/media/replays/9/stream')
    || str_contains($shared, 'id="download-video"')) {
    throw new RuntimeException('Shared video page must offer protected playback without download action');
}

$sharePage = false;
ob_start();
require dirname(__DIR__) . '/app/Views/public/share_video.php';
$detail = ob_get_clean();
if (!str_contains($detail, 'id="download-video"')) {
    throw new RuntimeException('Existing video detail download action was lost');
}
echo "PASS shared video playback and action separation\n";
