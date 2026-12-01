<?php
declare(strict_types=1);
require_once dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Repositories\ContentRepository;

$publicRoot=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-catalog-'.bin2hex(random_bytes(6));
$mediaDir=$publicRoot.'/uploads/replays/1';$datedDir=$mediaDir.'/2026/11';mkdir($datedDir,0755,true);
file_put_contents($mediaDir.'/first.mp4','catalogue fixture');
file_put_contents($datedDir.'/'.str_repeat('a',40).'.mp4','catalogue fixture');
$_ENV['SMARTDTM_VIDEO_PUBLIC_ROOT']=$publicRoot;
register_shutdown_function(static function()use($publicRoot,$mediaDir,$datedDir):void {unlink($mediaDir.'/first.mp4');unlink($datedDir.'/'.str_repeat('a',40).'.mp4');rmdir($datedDir);rmdir($mediaDir.'/2026');rmdir($mediaDir);rmdir($publicRoot.'/uploads/replays');rmdir($publicRoot.'/uploads');rmdir($publicRoot);});

$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
$db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,channel_id INTEGER,program_id INTEGER,slug TEXT,video_type TEXT,video_url TEXT,thumbnail TEXT,duration_seconds INTEGER,view_count INTEGER DEFAULT 0,published_at TEXT,status TEXT,original_language TEXT,download_allowed INTEGER,media_verified_at TEXT,rights_confirmed_at TEXT,available_until TEXT,deleted_at TEXT,encoding_status TEXT DEFAULT "ready",output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT,original_storage_key TEXT)');
$db->exec('CREATE TABLE replay_translations(replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT)');
$insert=$db->prepare('INSERT INTO replays(id,tenant_id,slug,video_type,video_url,published_at,status,media_verified_at,rights_confirmed_at,download_allowed) VALUES(?,?,?,?,?,?,?,?,?,?)');
$rows=[
    [1,1,'first','mp4','/uploads/replays/1/first.mp4','2026-01-01 00:00:00','published','2026-01-01 00:00:00','2026-01-01 00:00:00',0],
    [2,1,'youtube','mp4','https://youtube.com/archive.mp4','2026-03-01 00:00:00','published','2026-03-01 00:00:00','2026-03-01 00:00:00',0],
    [3,1,'unverified','mp4','/uploads/replays/1/unverified.mp4','2026-04-01 00:00:00','published',null,'2026-04-01 00:00:00',0],
    [4,1,'second','hls','https://live.fermekilo6.com/second.m3u8','2026-02-01 00:00:00','published','2026-02-01 00:00:00','2026-02-01 00:00:00',1],
    [5,2,'other-tenant','mp4','/uploads/replays/2/other.mp4','2026-05-01 00:00:00','published','2026-05-01 00:00:00','2026-05-01 00:00:00',0],
    [7,1,'missing-file','mp4','/uploads/replays/1/missing.mp4','2026-08-01 00:00:00','published','2026-08-01 00:00:00','2026-08-01 00:00:00',0],
];
foreach($rows as $row)$insert->execute($row);
$db->exec('UPDATE replays SET view_count=12 WHERE id=4');
$db->exec("UPDATE replays SET original_storage_key='private/source.mp4' WHERE id=1");
$repo=new ContentRepository($db);
$one=$repo->replays(1,['per_page'=>1,'page'=>1,'language'=>'fr']);
$two=$repo->replays(1,['per_page'=>1,'page'=>2,'language'=>'fr']);
$three=$repo->replays(1,['per_page'=>1,'page'=>3,'language'=>'fr']);
if(count($one)!==1||(int)$one[0]['id']!==4||(int)$one[0]['view_count']!==12||count($two)!==1||(int)$two[0]['id']!==1||$three!==[])throw new RuntimeException('VOD filtering, counts or pagination failed');
if($repo->replay(1,2)!==null||$repo->replay(1,3)!==null||$repo->replay(2,4)!==null)throw new RuntimeException('Private or unverified replay exposed');
if($repo->replay(1,4)['source_type']!=='SMARTDTM_HOSTED_REPLAY')throw new RuntimeException('Missing source marker');
if(array_key_exists('original_storage_key',$repo->replay(1,1)))throw new RuntimeException('Private source key exposed by public API');
$insert->execute([6,1,'relative','mp4','uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4','2026-01-02 00:00:00','published','2026-01-02 00:00:00','2026-01-02 00:00:00',0]);
$relative=$repo->replays(1,['q'=>'relative']);
if(count($relative)!==1||(int)$relative[0]['id']!==6||$relative[0]['video_url']!=='https://live.fermekilo6.com/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4')throw new RuntimeException('Valid relative hosted media omitted');
echo "PASS VOD SQL filtering, pagination, tenant and detail\n";
