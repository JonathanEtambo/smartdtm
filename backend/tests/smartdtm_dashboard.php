<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Repositories\AdminRepository;
$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn():string=>gmdate('Y-m-d H:i:s'));
$db->exec('CREATE TABLE tenants(id INTEGER PRIMARY KEY,name TEXT); CREATE TABLE smartdtm_members(id INTEGER PRIMARY KEY,tenant_id INTEGER,status TEXT,thoughts_role TEXT,thoughts_publish_enabled INTEGER); CREATE TABLE announcements(id INTEGER PRIMARY KEY,tenant_id INTEGER,author_member_id INTEGER,content_type TEXT,status TEXT,author_public_consent INTEGER,starts_at TEXT,ends_at TEXT); CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,deleted_at TEXT,status TEXT,encoding_status TEXT,media_verified_at TEXT,rights_confirmed_at TEXT,video_url TEXT,published_at TEXT,available_until TEXT); CREATE TABLE smartdtm_vod_playlists(id INTEGER PRIMARY KEY,tenant_id INTEGER,status TEXT); CREATE TABLE programs(id INTEGER PRIMARY KEY,tenant_id INTEGER,deleted_at TEXT,status TEXT,start_at TEXT)');
$past=gmdate('Y-m-d H:i:s',time()-3600);$future=gmdate('Y-m-d H:i:s',time()+3600);
$db->exec("INSERT INTO tenants VALUES(1,'Église DTM'),(2,'Autre'); INSERT INTO smartdtm_members VALUES(1,1,'active','pastor',1),(2,1,'active','member',0),(3,2,'active','pastor',1); INSERT INTO smartdtm_vod_playlists VALUES(1,1,'published'),(2,2,'published')");
$s=$db->prepare('INSERT INTO announcements VALUES(?,?,?,?,?,?,?,?)');$s->execute([1,1,null,'announcement','published',0,$past,$future]);$s->execute([2,1,1,'thought_day','published',1,$past,$future]);$s->execute([3,2,3,'thought_week','published',1,$past,$future]);
$s=$db->prepare('INSERT INTO replays VALUES(?,?,?,?,?,?,?,?,?,?)');$s->execute([1,1,null,'published','ready',$past,$past,'/uploads/replays/1/test.mp4',$past,$future]);$s->execute([2,1,null,'processing','pending',null,null,null,null,null]);$s->execute([3,2,null,'published','ready',$past,$past,'/uploads/replays/2/test.mp4',$past,$future]);
$db->prepare('INSERT INTO programs VALUES(1,1,NULL,"published",?)')->execute([$future]);
$dashboard=(new AdminRepository($db))->dashboard(1);
foreach(['members'=>2,'publishers'=>1,'announcements'=>1,'thoughts'=>1,'videos'=>1,'processing'=>1,'playlists'=>1,'programs'=>1] as $key=>$expected)if($dashboard[$key]!==$expected)throw new RuntimeException('Dashboard metric '.$key.' incorrect');
if($dashboard['church_name']!=='Église DTM')throw new RuntimeException('Church label incorrect');
echo "smartdtm_dashboard: live tenant metrics and church label OK\n";
