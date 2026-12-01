<?php
declare(strict_types=1);

require_once __DIR__ . '/autoload.php';
$envFile = dirname(__DIR__) . '/.env';
if (is_file($envFile)) {
    foreach (file($envFile, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) ?: [] as $line) {
        $line = trim($line);
        if ($line === '' || str_starts_with($line, '#') || !str_contains($line, '=')) continue;
        [$key, $value] = array_map('trim', explode('=', $line, 2));
        $key = ltrim($key, "\xEF\xBB\xBF");
        $value = trim($value, "\"'");
        $alreadyDefined = array_key_exists($key, $_ENV)
            || array_key_exists($key, $_SERVER)
            || (function_exists('getenv') && getenv($key) !== false);
        if (!$alreadyDefined) {
            $_ENV[$key] = $value;
            $_SERVER[$key] = $value;
            $disabled = array_map('trim', explode(',', (string)ini_get('disable_functions')));
            if (function_exists('putenv') && !in_array('putenv', $disabled, true)) {
                putenv("{$key}={$value}");
            }
        }
    }
}
$config = require dirname(__DIR__) . '/config/config.php';
date_default_timezone_set($config['timezone']);
defined('CHBP_BRAND_LOGO') || define('CHBP_BRAND_LOGO', '/assets/branding/smartdtm_logo_2026.png');
defined('CHBP_ASSET_VERSION') || define('CHBP_ASSET_VERSION', '20261202-1');

if (PHP_SAPI !== 'cli' && \Chbp\Support\SessionScope::needsSession((string)($_SERVER['REQUEST_URI']??'/'))) {
    session_name($config['session']['name']);
    session_set_cookie_params([
        'lifetime' => 0, 'path' => '/', 'secure' => $config['session']['secure'],
        'httponly' => true, 'samesite' => $config['session']['same_site'],
    ]);
    session_start();
    if(isset($_SESSION['user'])){
        $idleSeconds=max(300,(int)$config['session']['idle_minutes']*60);
        if(isset($_SESSION['_last_activity'])&&time()-(int)$_SESSION['_last_activity']>$idleSeconds){$_SESSION=[];session_destroy();session_start();}
        else $_SESSION['_last_activity']=time();
    }
}
return $config;
