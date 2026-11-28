<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Services\VideoProcessor;
use Chbp\Services\VideoStoragePaths;

$root=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-worker-'.bin2hex(random_bytes(6));
$private=$root.DIRECTORY_SEPARATOR.'private';
$public=$root.DIRECTORY_SEPARATOR.'public';
mkdir($private,0700,true);
mkdir($public,0700,true);
try {
    $db=new PDO('sqlite::memory:');
    $db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
    $db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,original_storage_key TEXT,original_format TEXT,rights_confirmed_at TEXT,requested_status TEXT,encoding_status TEXT,status TEXT,encoding_error TEXT,video_url TEXT,encoding_queued_at TEXT,encoding_started_at TEXT,encoding_finished_at TEXT)');
    $db->exec("INSERT INTO replays VALUES(1,1,'../outside.mp4','mp4','2026-11-25','published','pending','processing',NULL,NULL,NULL,NULL,NULL)");
    $old=gmdate('Y-m-d H:i:s',time()-5*3600);$current=gmdate('Y-m-d H:i:s');
    $s=$db->prepare("INSERT INTO replays VALUES(?,1,'../outside.mp4','mp4','2026-11-25','published','running','processing',NULL,NULL,NULL,?,NULL)");
    $s->execute([2,$old]);$s->execute([3,$current]);$s->execute([4,null]);
    $processor=new VideoProcessor($db,$private,$public,'missing-ffprobe-for-test','missing-ffmpeg-for-test');
    $held=fopen($private.DIRECTORY_SEPARATOR.'.video-worker.lock','c');if($held===false||!flock($held,LOCK_EX|LOCK_NB))throw new RuntimeException('Test lock unavailable');
    if($processor->processNext()||$processor->outcome()!=='busy')throw new RuntimeException('Concurrent worker was not excluded');
    flock($held,LOCK_UN);fclose($held);
    try{VideoStoragePaths::assertSafe($public.DIRECTORY_SEPARATOR.'uploads',$public);throw new RuntimeException('Private media root inside public was accepted');}catch(InvalidArgumentException){}
    if(!$processor->processNext())throw new RuntimeException('Queue was not claimed');
    $row=$db->query('SELECT encoding_status,status,encoding_error,video_url FROM replays WHERE id=1')->fetch(PDO::FETCH_ASSOC);
    if($row['encoding_status']!=='failed'||$row['status']!=='failed'||$row['encoding_error']!=='SOURCE_KEY_INVALID'||$row['video_url']!==null)throw new RuntimeException('Unsafe source was not rejected');
    if(!$processor->processNext())throw new RuntimeException('Abandoned job was not requeued');
    $recovered=$db->query('SELECT encoding_status FROM replays WHERE id=2')->fetchColumn();
    if($recovered!=='failed')throw new RuntimeException('Recovered job was not processed safely');
    if($db->query('SELECT encoding_status FROM replays WHERE id=3')->fetchColumn()!=='running'||$db->query('SELECT encoding_status FROM replays WHERE id=4')->fetchColumn()!=='running')throw new RuntimeException('Current or legacy running job was reclaimed');
    if($processor->processNext())throw new RuntimeException('Failed job was retried automatically');
    echo "PASS video worker lock, unsafe source rejection, abandoned recovery and active-job preservation\n";
} finally {
    $log=$private.DIRECTORY_SEPARATOR.'processing.log';
    if(is_file($log))unlink($log);
    $lock=$private.DIRECTORY_SEPARATOR.'.video-worker.lock';if(is_file($lock))unlink($lock);
    rmdir($private);
    rmdir($public);
    rmdir($root);
}
