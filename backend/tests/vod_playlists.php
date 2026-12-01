<?php
declare(strict_types=1);
require_once dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Repositories\VodPlaylistRepository;

$publicRoot=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-playlists-'.bin2hex(random_bytes(6));
$mediaDir=$publicRoot.'/uploads/replays/1';mkdir($mediaDir,0755,true);
file_put_contents($mediaDir.'/original.mp4','catalogue fixture');
$_ENV['SMARTDTM_VIDEO_PUBLIC_ROOT']=$publicRoot;
register_shutdown_function(static function()use($publicRoot,$mediaDir):void {unlink($mediaDir.'/original.mp4');rmdir($mediaDir);rmdir($publicRoot.'/uploads/replays');rmdir($publicRoot.'/uploads');rmdir($publicRoot);});

$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);$db->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE,PDO::FETCH_ASSOC);
$db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,channel_id INTEGER,program_id INTEGER,slug TEXT,video_type TEXT,video_url TEXT,thumbnail TEXT,duration_seconds INTEGER,view_count INTEGER DEFAULT 0,published_at TEXT,status TEXT,original_language TEXT,download_allowed INTEGER,media_verified_at TEXT,rights_confirmed_at TEXT,available_until TEXT,deleted_at TEXT,encoding_status TEXT DEFAULT "ready",encoding_error TEXT,output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT)');
$db->exec('CREATE TABLE replay_translations(replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT)');
$db->exec('CREATE TABLE smartdtm_vod_playlists(id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,title TEXT,description TEXT,thumbnail TEXT,status TEXT,display_order INTEGER)');
$db->exec('CREATE TABLE smartdtm_vod_playlist_items(playlist_id INTEGER,tenant_id INTEGER,replay_id INTEGER,display_order INTEGER,PRIMARY KEY(playlist_id,replay_id))');
$db->exec("INSERT INTO replays(id,tenant_id,slug,video_type,video_url,published_at,status,media_verified_at,rights_confirmed_at,download_allowed) VALUES(1,1,'original','mp4','/uploads/replays/1/original.mp4','2026-01-01 00:00:00','published','2026-01-01 00:00:00','2026-01-01 00:00:00',0),(2,2,'foreign','mp4','/uploads/replays/2/foreign.mp4','2026-01-01 00:00:00','published','2026-01-01 00:00:00','2026-01-01 00:00:00',0),(3,1,'unverified','mp4','/uploads/replays/1/unverified.mp4','2026-01-01 00:00:00','published',NULL,'2026-01-01 00:00:00',0)");
$repo=new VodPlaylistRepository($db);
$id=$repo->save(1,null,['title'=>'Enseignements','description'=>null,'thumbnail'=>null,'status'=>'published','display_order'=>2],[1]);
$list=$repo->publicList(1);
if(count($list)!==1||$list[0]['video_count']!==1||count($repo->publicVideos(1,$id))!==1||$repo->publicList(2)!==[])throw new RuntimeException('Public VOD playlist isolation failed');
try{$repo->save(1,$id,['title'=>'Broken','description'=>null,'thumbnail'=>null,'status'=>'published','display_order'=>2],[2]);throw new RuntimeException('Foreign replay accepted');}catch(InvalidArgumentException){}
if(count($repo->publicVideos(1,$id))!==1)throw new RuntimeException('Playlist replacement did not roll back');
// An associated video can remain pending without being exposed as playable.
$repo->save(1,$id,['title'=>'Enseignements','description'=>null,'thumbnail'=>null,'status'=>'published','display_order'=>2],[1,3]);
if(count($repo->adminItems(1,$id))!==2||count($repo->publicVideos(1,$id))!==1||$repo->publicList(1)[0]['video_count']!==1)throw new RuntimeException('Pending playlist item was exposed or lost');
if($repo->addVideo(1,$id,2)||$repo->addVideo(1,$id,3))throw new RuntimeException('Foreign or duplicate video accepted');
if(!$repo->removeVideo(1,$id,3)||$repo->removeVideo(2,$id,1)||$repo->removeVideo(1,$id,3))throw new RuntimeException('Playlist removal was not tenant scoped');
if(count($repo->adminItems(1,$id))!==1||(int)$db->query('SELECT COUNT(*) FROM replays WHERE id=3')->fetchColumn()!==1)throw new RuntimeException('Playlist removal deleted the video itself');
if(!$repo->addVideo(1,$id,3)||count($repo->adminItems(1,$id))!==2)throw new RuntimeException('Video could not be added back to playlist');
if($repo->moveVideo(2,$id,1,'down')||!$repo->moveVideo(1,$id,1,'down')||(int)$repo->adminItems(1,$id)[0]['replay_id']!==3)throw new RuntimeException('Playlist ordering failed');
if(!$repo->moveVideo(1,$id,1,'up')||(int)$repo->adminItems(1,$id)[0]['replay_id']!==1||$repo->moveVideo(1,$id,1,'up'))throw new RuntimeException('Playlist ordering bounds failed');
defined('CHBP_ASSET_VERSION')||define('CHBP_ASSET_VERSION','test');
defined('CHBP_BRAND_LOGO')||define('CHBP_BRAND_LOGO','/assets/logo.png');
$playlist=$repo->publicFind(1,$id);$videos=$repo->publicVideos(1,$id);
ob_start();require dirname(__DIR__).'/app/Views/public/playlist.php';$html=(string)ob_get_clean();
if(!str_contains($html,'id="vod-player"')||!str_contains($html,'original.mp4')||str_contains($html,'unverified.mp4')||str_contains($html,'autoplay'))throw new RuntimeException('Public playlist player exposed unavailable video or autoplayed');
echo "PASS VOD playlists publication, membership and tenant isolation\n";
