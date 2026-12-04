<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,status TEXT,encoding_status TEXT,media_verified_at TEXT,rights_confirmed_at TEXT,deleted_at TEXT,published_at TEXT,available_until TEXT,view_count INTEGER DEFAULT 0);
CREATE TABLE youtube_channels(id INTEGER PRIMARY KEY,church_id INTEGER,is_active INTEGER);
CREATE TABLE youtube_videos(id INTEGER PRIMARY KEY,channel_id INTEGER,broadcast_type TEXT,actual_end_at TEXT,last_checked_at TEXT,smartdtm_view_count INTEGER DEFAULT 0);
CREATE TABLE smartdtm_media_view_events(tenant_id INTEGER,media_kind TEXT,media_id INTEGER,event_id TEXT,UNIQUE(tenant_id,media_kind,media_id,event_id));');
$db->exec('INSERT INTO replays(id,tenant_id,status,encoding_status,media_verified_at,rights_confirmed_at) VALUES(9,1,"published","ready","2026-01-01","2026-01-01"),(10,2,"published","ready","2026-01-01","2026-01-01"),(11,1,"processing","pending",NULL,NULL)');
$db->exec('INSERT INTO youtube_channels(id,church_id,is_active) VALUES(3,1,1),(4,2,1)');
$s=$db->prepare('INSERT INTO youtube_videos(id,channel_id,broadcast_type,last_checked_at) VALUES(8,3,"live",:now),(9,4,"live",:now),(10,3,"completed",:now)');$s->execute(['now'=>gmdate('Y-m-d H:i:s')]);
$db->exec('INSERT INTO youtube_videos(id,channel_id,broadcast_type,last_checked_at) VALUES(12,3,"live","2020-01-01 00:00:00")');
$views=new Chbp\Services\MediaViewService($db);
$first=str_repeat('a',32);$second=str_repeat('b',32);
if($views->record(1,'replay',9,$first)!==1||$views->record(1,'replay',9,$first)!==1||$views->record(1,'replay',9,$second)!==2)throw new RuntimeException('Replay count or idempotency failed');
if($views->record(1,'live',8,$first)!==1||$views->record(1,'live',8,$first)!==1)throw new RuntimeException('Live count or idempotency failed');
foreach([['replay',10],['replay',11],['live',9],['live',10],['live',12]] as [$kind,$id]){
    try{$views->record(1,$kind,$id,$first);throw new RuntimeException('Unpublished or foreign media counted');}
    catch(OutOfBoundsException){}
}
if((int)$db->query('SELECT view_count FROM replays WHERE id=9')->fetchColumn()!==2)throw new RuntimeException('Replay counter wrong');
echo "media_views: playback counts, duplicate events, tenant and publication checks OK\n";
