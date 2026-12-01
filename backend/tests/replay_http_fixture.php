<?php
declare(strict_types=1);
// Local-only router for an HTTP smoke test of ReplayController::store.
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Controllers\Admin\ReplayController;
use Chbp\Services\AuditService;
use Chbp\Services\UploadService;
use Chbp\Services\VideoStoragePaths;

if(PHP_SAPI!=='cli-server'||($_SERVER['REMOTE_ADDR']??'')!=='127.0.0.1'){http_response_code(404);exit;}
set_exception_handler(static function(Throwable $e):void {http_response_code(500);header('Content-Type: application/json; charset=utf-8');echo json_encode(['error'=>$e->getMessage()]);});
$root=(string)getenv('SMARTDTM_UPLOAD_TEST_ROOT');
if($root===''||!str_contains(str_replace('\\','/',$root),'/smartdtm-upload-http-')){http_response_code(500);exit;}
$db=new PDO('sqlite:'.$root.'/fixture.sqlite');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn():string=>gmdate('Y-m-d H:i:s'));
$db->exec('CREATE TABLE IF NOT EXISTS replays(id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,channel_id INTEGER,program_id INTEGER,category_id INTEGER,slug TEXT,video_type TEXT,video_url TEXT,thumbnail TEXT,duration_seconds INTEGER,view_count INTEGER DEFAULT 0,published_at TEXT,available_until TEXT,status TEXT,original_language TEXT,created_by INTEGER,media_verified_at TEXT,rights_confirmed_at TEXT,download_allowed INTEGER,original_storage_key TEXT,original_format TEXT,original_file_bytes INTEGER,requested_status TEXT,encoding_status TEXT,encoding_error TEXT,encoding_queued_at TEXT,encoding_started_at TEXT,encoding_finished_at TEXT,output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT,encoded_at TEXT);
CREATE TABLE IF NOT EXISTS replay_translations(replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT,full_description TEXT);
CREATE TABLE IF NOT EXISTS channels(id INTEGER PRIMARY KEY,tenant_id INTEGER,name TEXT);
CREATE TABLE IF NOT EXISTS smartdtm_vod_playlists(id INTEGER PRIMARY KEY,tenant_id INTEGER,title TEXT,status TEXT,display_order INTEGER);
CREATE TABLE IF NOT EXISTS audit_logs(tenant_id INTEGER,user_id INTEGER,action TEXT,entity_type TEXT,entity_id INTEGER,old_values TEXT,new_values TEXT,ip_address TEXT,user_agent TEXT);');
$_SESSION['user']=['id'=>1,'tenant_id'=>1,'role'=>'tenant_admin','email'=>'admin@example.test'];
$_SESSION['_csrf']='test-csrf';
defined('CHBP_BRAND_LOGO')||define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo.png');
defined('CHBP_ASSET_VERSION')||define('CHBP_ASSET_VERSION','test');
$config=['upload'=>['video_mb'=>50,'image_mb'=>5],'vod'=>['private_root'=>$root.'/private','public_root'=>$root.'/public','site_url'=>'https://smartdtm.test','direct_mp4'=>getenv('SMARTDTM_DIRECT_TEST')==='1']];
$controller=new ReplayController($db,new AuditService($db),new UploadService(),$config);
$path=(string)(parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH)?:'/');
if($path==='/admin/replays'&&($_SERVER['REQUEST_METHOD']??'')==='POST'){
    if(isset($_GET['fail_db']))$db->exec("CREATE TEMP TRIGGER fail_replay_translation BEFORE INSERT ON replay_translations BEGIN SELECT RAISE(ABORT,'TEST_DB_FAILURE'); END");
    $controller->store();
}
if(preg_match('#^/admin/replays/(\d+)/preview$#D',$path,$match)&&($_SERVER['REQUEST_METHOD']??'')==='GET')$controller->preview((int)$match[1]);
if(preg_match('#^/admin/replays/(\d+)/finalize-direct$#D',$path,$match)&&($_SERVER['REQUEST_METHOD']??'')==='POST')$controller->finalizeDirect((int)$match[1]);
if($path==='/test-state'&&($_SERVER['REQUEST_METHOD']??'')==='GET'){
    header('Content-Type: application/json; charset=utf-8');
    $rows=$db->query('SELECT id,status,encoding_status,encoding_started_at,original_storage_key,original_file_bytes,video_url,output_file_bytes,output_sha256,media_verified_at,rights_confirmed_at FROM replays ORDER BY id')->fetchAll();
    foreach($rows as &$row){$key=(string)($row['original_storage_key']??'');$path=$root.'/private/'.str_replace('/',DIRECTORY_SEPARATOR,$key);try{$file=VideoStoragePaths::existingFile($root.'/private',$path);$row['actual_file_bytes']=filesize($file);}catch(Throwable){$row['actual_file_bytes']=null;}}unset($row);
    echo json_encode($rows,JSON_UNESCAPED_SLASHES);exit;
}
http_response_code(404);
