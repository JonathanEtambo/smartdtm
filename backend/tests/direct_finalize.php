<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Controllers\Admin\ReplayController;
use Chbp\Services\AuditService;
use Chbp\Services\UploadService;

$root=sys_get_temp_dir().'/smartdtm-finalize-'.bin2hex(random_bytes(8));
$private=$root.'/private';$public=$root.'/public';$key='1/2026/11/'.str_repeat('d',40).'.mp4';
mkdir($private.'/1/2026/11',0700,true);mkdir($public,0755,true);
$fixture=dirname(__DIR__,2).'/assets/videos/chbp_intro.mp4';copy($fixture,$private.'/'.$key);
$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn():string=>gmdate('Y-m-d H:i:s'));
$db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,status TEXT,requested_status TEXT,encoding_status TEXT,encoding_error TEXT,rights_confirmed_at TEXT,original_storage_key TEXT,original_file_bytes INTEGER,video_type TEXT,video_url TEXT,media_verified_at TEXT,output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT,encoded_at TEXT,encoding_finished_at TEXT);
CREATE TABLE audit_logs(tenant_id INTEGER,user_id INTEGER,action TEXT,entity_type TEXT,entity_id INTEGER,old_values TEXT,new_values TEXT,ip_address TEXT,user_agent TEXT);');
$s=$db->prepare("INSERT INTO replays(id,tenant_id,status,requested_status,encoding_status,rights_confirmed_at,original_storage_key,original_file_bytes) VALUES(8,1,'processing','published','pending','2026-11-28 00:00:00',:key,:bytes)");
$s->execute(['key'=>$key,'bytes'=>filesize($fixture)]);
$_SESSION['user']=['id'=>1,'tenant_id'=>1,'role'=>'tenant_admin'];$_SESSION['_csrf']='test-token';$_POST['_csrf']='test-token';
register_shutdown_function(static function()use($db,$root,$private,$public,$key,$fixture):void {
    $row=$db->query('SELECT * FROM replays WHERE id=8')->fetch(PDO::FETCH_ASSOC);
    $target=$public.(string)($row['video_url']??'');
    $okay=$row['status']==='published'&&$row['encoding_status']==='ready'&&$row['media_verified_at']!==null&&$row['output_file_bytes']==filesize($fixture)&&is_file($target)&&hash_file('sha256',$target)===$row['output_sha256'];
    if(is_file($target))unlink($target);if(is_file($private.'/'.$key))unlink($private.'/'.$key);
    foreach([$public.'/uploads/replays/1/2026/11',$public.'/uploads/replays/1/2026',$public.'/uploads/replays/1',$public.'/uploads/replays',$public.'/uploads',$public,$private.'/1/2026/11',$private.'/1/2026',$private.'/1',$private] as $dir)if(is_dir($dir))rmdir($dir);
    if(is_dir($root))rmdir($root);
    if(!$okay)throw new RuntimeException('Direct finalization did not publish a verified row');
    echo "direct_finalize: pending original -> ready/published with checked public MP4 OK\n";
});
(new ReplayController($db,new AuditService($db),new UploadService(),['vod'=>['private_root'=>$private,'public_root'=>$public,'direct_mp4'=>true]]))->finalizeDirect(8);
