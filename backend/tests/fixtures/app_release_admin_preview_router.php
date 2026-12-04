<?php
declare(strict_types=1);
if(str_starts_with((string)parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH),'/assets/'))return false;
require dirname(__DIR__,2).'/bootstrap/autoload.php';
define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo_2026.png');
define('CHBP_ASSET_VERSION','preview');
$_SESSION['user']=['id'=>1,'role'=>'tenant_admin','tenant_id'=>1,'email'=>'admin@example.test'];
$items=[];
$latest=['android'=>null,'windows'=>null];
$stats=['versions'=>0,'completed_transfers'=>0,'last_published_at'=>null];
$limits=['max_mb'=>700,'php_upload'=>'50M','php_post'=>'60M'];
$error=null;
require dirname(__DIR__,2).'/app/Views/admin/app_releases/index.php';
