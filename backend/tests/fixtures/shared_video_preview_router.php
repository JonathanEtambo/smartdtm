<?php
declare(strict_types=1);

$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
if (is_file(dirname(__DIR__, 2) . '/public' . $path)) return false;

if ($path === '/v/' . str_repeat('a', 48)) {
    define('CHBP_BRAND_LOGO', '/assets/branding/smartdtm_logo.png');
    define('CHBP_ASSET_VERSION', 'local-preview');
    $video = [
        'title' => 'Vidéo de test locale',
        'short_description' => 'Prévisualisation locale du lecteur partagé.',
        'video_url' => '/api/v1/media/replays/9/stream',
        'thumbnail_url' => '/assets/branding/smartdtm_logo.png',
        'download_allowed' => true,
    ];
    $shareCode = str_repeat('a', 48);
    $sharePage = true;
    require dirname(__DIR__, 2) . '/app/Views/public/share_video.php';
    exit;
}
if ($path === '/api/v1/media/replays/9/guest-access' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    header('Content-Type: application/json');
    echo '{"access_token":"local-test-only"}';
    exit;
}
if ($path === '/api/v1/media/replays/9/stream') {
    $file = dirname(__DIR__, 3) . '/assets/videos/chbp_intro.mp4';
    $size = filesize($file);
    $start = 0;
    $end = $size - 1;
    if (preg_match('/^bytes=(\d+)-(\d*)$/', $_SERVER['HTTP_RANGE'] ?? '', $matches)) {
        $start = min($end, (int)$matches[1]);
        if ($matches[2] !== '') $end = min($end, (int)$matches[2]);
        http_response_code(206);
        header("Content-Range: bytes $start-$end/$size");
    }
    header('Content-Type: video/mp4');
    header('Accept-Ranges: bytes');
    header('Content-Length: ' . ($end - $start + 1));
    $stream = fopen($file, 'rb');
    fseek($stream, $start);
    $remaining = $end - $start + 1;
    while ($remaining > 0) {
        $chunk = fread($stream, min(65536, $remaining));
        if ($chunk === false || $chunk === '') break;
        echo $chunk;
        $remaining -= strlen($chunk);
    }
    fclose($stream);
    exit;
}
http_response_code(404);
echo 'Fixture route not found';
