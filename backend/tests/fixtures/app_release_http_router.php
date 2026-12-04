<?php
declare(strict_types=1);
require dirname(__DIR__,2).'/bootstrap/autoload.php';

use Chbp\Controllers\AppReleasePublicController;

$root=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-release-http-fixture';
if(!is_dir($root))mkdir($root,0700,true);
$key=str_repeat('c',64).'.apk';
$path=$root.DIRECTORY_SEPARATOR.$key;
if(!is_file($path))file_put_contents($path,str_repeat('A',1048576));
$hash=hash_file('sha256',$path);
$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE smartdtm_app_releases (id INTEGER PRIMARY KEY,tenant_id INTEGER,app_key TEXT,platform TEXT,version_name TEXT,build_number INTEGER,channel TEXT,release_notes TEXT,minimum_os_version TEXT,file_name TEXT,storage_key TEXT,file_size INTEGER,sha256 TEXT,status TEXT,published_at TEXT,created_at TEXT,completed_transfers INTEGER DEFAULT 0)');
$insert=$db->prepare('INSERT INTO smartdtm_app_releases(id,tenant_id,app_key,platform,version_name,build_number,channel,release_notes,file_name,storage_key,file_size,sha256,status,published_at,created_at) VALUES (:id,1,\'smartdtm\',\'android\',\'1.0.1\',2,\'stable\',\'Fixture HTTP locale\',\'fixture.apk\',:key,1048576,:hash,:status,CURRENT_TIMESTAMP,CURRENT_TIMESTAMP)');
foreach([1=>'published',2=>'draft'] as $id=>$status)$insert->execute(['id'=>$id,'key'=>$key,'hash'=>$hash,'status'=>$status]);
$config=['app_releases'=>['private_root'=>$root,'staging_root'=>$root.DIRECTORY_SEPARATOR.'staging','public_root'=>dirname(__DIR__,2).DIRECTORY_SEPARATOR.'public']];
$controller=new AppReleasePublicController($db,$config);
$route=(string)parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH);
if($route==='/api/v1/app-releases/latest')$controller->latest(1);
if($route==='/telecharger'){define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo_2026.png');define('CHBP_ASSET_VERSION','fixture');$controller->page(1);}
if(preg_match('#^/download/android/(latest|[12])$#',$route,$match))$controller->download(1,'android',$match[1]==='latest'?null:(int)$match[1],($_SERVER['REQUEST_METHOD']??'GET')==='HEAD');
http_response_code(404);
echo 'Not found';
