<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli')exit(1);
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Controllers\Admin\ReplayController;
use Chbp\Services\AuditService;
use Chbp\Services\UploadService;

$_SESSION=['user'=>['id'=>7,'tenant_id'=>1,'role'=>'tenant_admin'],'_csrf'=>str_repeat('a',64)];
$_POST=['_csrf'=>str_repeat('a',64),'title'=>'Nouveau titre','description'=>'Nouvelle description',
    'presenter'=>'Pasteur DTM','status'=>'published','published_at'=>'2026-11-28T10:23',
    'available_until'=>'','playlist_ids'=>['4']];
$_FILES=[];
$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,deleted_at TEXT,original_language TEXT,slug TEXT,status TEXT,requested_status TEXT,encoding_status TEXT,video_url TEXT,media_verified_at TEXT,rights_confirmed_at TEXT,thumbnail TEXT,presenter TEXT,published_at TEXT,available_until TEXT,updated_by INTEGER)');
$db->exec("INSERT INTO replays VALUES(9,1,NULL,'fr','video-9','published','published','ready','/uploads/verified.mp4','2026-11-28 10:00:00','2026-11-28 10:00:00',NULL,NULL,NULL,NULL,NULL)");
$db->exec('CREATE TABLE replay_translations(id INTEGER PRIMARY KEY,replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT,full_description TEXT)');
$db->exec("INSERT INTO replay_translations VALUES(1,9,'fr','Ancien titre','Ancienne description','Ancienne description')");
$db->exec('CREATE TABLE smartdtm_vod_playlists(id INTEGER PRIMARY KEY,tenant_id INTEGER,title TEXT,status TEXT)');
$db->exec("INSERT INTO smartdtm_vod_playlists VALUES(3,1,'Ancienne','published'),(4,1,'Nouvelle','published'),(5,2,'Autre église','published')");
$db->exec('CREATE TABLE smartdtm_vod_playlist_items(playlist_id INTEGER,tenant_id INTEGER,replay_id INTEGER,display_order INTEGER)');
$db->exec('INSERT INTO smartdtm_vod_playlist_items VALUES(3,1,9,0)');
$db->exec('CREATE TABLE audit_logs(tenant_id INTEGER,user_id INTEGER,action TEXT,entity_type TEXT,entity_id INTEGER,old_values TEXT,new_values TEXT,ip_address TEXT,user_agent TEXT)');
register_shutdown_function(static function()use($db):void{
    $row=$db->query('SELECT status,video_url,presenter,published_at FROM replays WHERE id=9')->fetch(PDO::FETCH_ASSOC);
    $translation=$db->query('SELECT title,full_description FROM replay_translations WHERE replay_id=9')->fetch(PDO::FETCH_ASSOC);
    $playlists=$db->query('SELECT playlist_id FROM smartdtm_vod_playlist_items WHERE replay_id=9')->fetchAll(PDO::FETCH_COLUMN);
    if($row['video_url']!=='/uploads/verified.mp4'||$row['status']!=='published'||$row['presenter']!=='Pasteur DTM'||$row['published_at']!=='2026-11-28 10:23:00'||$translation['title']!=='Nouveau titre'||$translation['full_description']!=='Nouvelle description'||array_map('intval',$playlists)!==[4]){
        throw new RuntimeException('Replay editor failed to save metadata or changed media source');
    }
    echo "replay_editor_update: metadata, playlist, and immutable media source OK\n";
});
(new ReplayController($db,new AuditService($db),new UploadService(),[]))->update(9);
