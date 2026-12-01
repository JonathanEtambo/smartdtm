<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
$root=sys_get_temp_dir().'/smartdtm-secure-catalog-'.bin2hex(random_bytes(6));
$path=$root.'/uploads/replays/1/2026/11';mkdir($path,0755,true);$name=str_repeat('e',40).'.mp4';file_put_contents($path.'/'.$name,'private media fixture');
$_ENV['SMARTDTM_SECURE_MEDIA']='true';$_ENV['SMARTDTM_VIDEO_PROTECTED_ROOT']=$root;$_ENV['SMARTDTM_SHARE_KEY']=bin2hex(random_bytes(32));
try{
    $db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);$db->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
    $db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,channel_id INTEGER,program_id INTEGER,slug TEXT,video_type TEXT,video_url TEXT,thumbnail TEXT,duration_seconds INTEGER,view_count INTEGER DEFAULT 0,published_at TEXT,status TEXT,original_language TEXT,download_allowed INTEGER,media_verified_at TEXT,rights_confirmed_at TEXT,available_until TEXT,deleted_at TEXT,encoding_status TEXT,output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT);CREATE TABLE replay_translations(replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT)');
    $s=$db->prepare("INSERT INTO replays(id,tenant_id,slug,video_type,video_url,published_at,status,media_verified_at,rights_confirmed_at,download_allowed,encoding_status) VALUES(8,1,'private','mp4',:url,'2026-01-01 00:00:00','published','2026-01-01 00:00:00','2026-01-01 00:00:00',1,'ready')");
    $s->execute(['url'=>'/uploads/replays/1/2026/11/'.$name]);
    $row=(new Chbp\Repositories\ContentRepository($db))->replay(1,8);
    if(!$row||$row['video_url']!=='https://live.fermekilo6.com/api/v1/media/replays/8/stream'||!str_starts_with((string)$row['share_url'],'https://live.fermekilo6.com/v/'))throw new RuntimeException('Protected catalog leaked physical media URL');
    echo "secure_catalog: protected route and opaque share link OK\n";
}finally{
    unset($_ENV['SMARTDTM_SECURE_MEDIA'],$_ENV['SMARTDTM_VIDEO_PROTECTED_ROOT'],$_ENV['SMARTDTM_SHARE_KEY']);
    unlink($path.'/'.$name);foreach([$path,$root.'/uploads/replays/1/2026',$root.'/uploads/replays/1',$root.'/uploads/replays',$root.'/uploads',$root] as $dir)rmdir($dir);
}
