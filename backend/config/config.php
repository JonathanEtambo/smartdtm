<?php
declare(strict_types=1);
$env = static function(string $key, string $default = ''): string {
    if (array_key_exists($key, $_ENV)) return (string)$_ENV[$key];
    if (array_key_exists($key, $_SERVER)) return (string)$_SERVER[$key];
    if (function_exists('getenv')) {
        $value = getenv($key);
        if ($value !== false) return (string)$value;
    }
    return $default;
};
$host = $env('DB_HOST', '127.0.0.1');
$port = $env('DB_PORT', '3306');
$database = $env('DB_DATABASE');
$charset = $env('DB_CHARSET', 'utf8mb4');
return [
    'name' => $env('APP_NAME', 'SmartDTM'),
    'church_tenant_id' => max(0, (int)$env('SMARTDTM_CHURCH_TENANT_ID', '0')),
    'environment' => $env('APP_ENV', 'production'),
    'debug' => filter_var($env('APP_DEBUG', 'false'), FILTER_VALIDATE_BOOL),
    'url' => $env('APP_URL', 'http://localhost:8080'),
    'admin_url' => $env('ADMIN_URL', 'http://localhost:8080/admin'),
    'timezone' => $env('APP_TIMEZONE', 'Africa/Kinshasa'),
    'cors_origins' => array_values(array_filter(array_map('trim', explode(',', $env('CORS_ALLOWED_ORIGINS'))))),
    'database' => [
        'dsn' => $env('DB_DSN') ?: "mysql:host={$host};port={$port};dbname={$database};charset={$charset}",
        'user' => $env('DB_USERNAME'), 'password' => $env('DB_PASSWORD'),
    ],
    'session' => [
        'name' => $env('SESSION_NAME', 'smartdtm_admin'),
        'secure' => filter_var($env('SESSION_SECURE', 'true'), FILTER_VALIDATE_BOOL),
        'same_site' => $env('SESSION_SAME_SITE', 'Lax'),
        'idle_minutes' => max(5, (int)$env('SESSION_IDLE_MINUTES', '30')),
    ],
    'languages' => array_values(array_filter(array_map('trim',explode(',', $env('SUPPORTED_LANGUAGES', 'fr,en,ru'))),static fn(string $language):bool=>preg_match('/^[a-z]{2}$/D',$language)===1)),
    'default_language' => $env('DEFAULT_LANGUAGE', 'fr'),
    'upload' => ['image_mb' => (int)$env('UPLOAD_MAX_IMAGE_MB', '5'), 'video_mb' => (int)$env('UPLOAD_MAX_VIDEO_MB', '50')],
    'vod' => [
        'site_url' => $env('SMARTDTM_VOD_SITE_URL', 'https://live.fermekilo6.com'),
        'direct_mp4' => filter_var($env('SMARTDTM_DIRECT_MP4', 'true'), FILTER_VALIDATE_BOOL),
        'private_root' => $env('SMARTDTM_VIDEO_PRIVATE_ROOT') ?: dirname(__DIR__).'/storage/private/video-intake',
        'public_root' => $env('SMARTDTM_VIDEO_PUBLIC_ROOT') ?: dirname(__DIR__).'/public',
        'ffmpeg_bin' => $env('SMARTDTM_FFMPEG_BIN', 'ffmpeg'),
        'ffprobe_bin' => $env('SMARTDTM_FFPROBE_BIN', 'ffprobe'),
        'transcode_threads' => max(1,min(4,(int)$env('SMARTDTM_TRANSCODE_THREADS','2'))),
        'secure_media' => filter_var($env('SMARTDTM_SECURE_MEDIA', 'false'), FILTER_VALIDATE_BOOL),
        'protected_root' => $env('SMARTDTM_VIDEO_PROTECTED_ROOT') ?: dirname(__DIR__).'/storage/private/video-delivery',
        'share_key' => $env('SMARTDTM_SHARE_KEY'),
    ],
    'app_releases' => [
        'private_root' => $env('SMARTDTM_APP_RELEASES_PRIVATE_ROOT') ?: dirname(dirname(__DIR__)).'/smartdtm-private/app-releases',
        'staging_root' => $env('SMARTDTM_APP_RELEASES_STAGING_ROOT') ?: dirname(dirname(__DIR__)).'/smartdtm-private/app-release-staging',
        'max_bytes' => max(1,min(2048,(int)$env('SMARTDTM_APP_RELEASE_MAX_MB','700')))*1048576,
        'public_root' => realpath((string)($_SERVER['DOCUMENT_ROOT']??'')) ?: dirname(__DIR__),
    ],
    'youtube' => [
        'api_key' => $env('YOUTUBE_API_KEY'),
        'enabled' => filter_var($env('YOUTUBE_API_ENABLED', 'false'), FILTER_VALIDATE_BOOL),
        'sync_enabled' => filter_var($env('YOUTUBE_SYNC_ENABLED', 'false'), FILTER_VALIDATE_BOOL),
        'search_daily_limit' => max(0, (int)$env('YOUTUBE_SEARCH_DAILY_LIMIT', '80')),
        'daily_budget' => max(0, (int)$env('YOUTUBE_DAILY_BUDGET', '10000')),
        'reserve_units' => max(0, (int)$env('YOUTUBE_QUOTA_RESERVE', '1000')),
        'cache_ttl' => max(30, min(3600, (int)$env('YOUTUBE_CACHE_TTL', '300'))),
        'tenant_id' => max(0, (int)$env('SMARTDTM_CHURCH_TENANT_ID', '0')),
        'storage' => dirname(__DIR__).'/storage/youtube',
    ],
    'streaming' => [
        'heartbeat_token' => $env('BROADCASTER_HEARTBEAT_TOKEN'),
        'allowed_hosts' => array_values(array_filter(array_map('trim', explode(',', $env('STREAM_ALLOWED_HOSTS', '127.0.0.1,localhost'))))),
        'offline_seconds' => max(90, (int)$env('HEARTBEAT_OFFLINE_SECONDS', '120')),
        'tenant_id' => max(1, (int)$env('BROADCASTER_TENANT_ID', '1')),
    ],
];
