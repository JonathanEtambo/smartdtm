<?php
declare(strict_types=1);
if(str_starts_with((string)parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH),'/assets/'))return false;
define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo_2026.png');
define('CHBP_ASSET_VERSION','preview');
$latest=['android'=>null,'windows'=>null];
$history=[];
require dirname(__DIR__,2).'/app/Views/public/app_downloads.php';
