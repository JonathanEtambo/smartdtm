<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Repositories\ClientFeaturesRepository;

function check(bool $ok): void { if (!$ok) throw new RuntimeException("Client feature test failed"); }
$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn()=>gmdate('Y-m-d H:i:s'));
$db->exec('CREATE TABLE tenants(id INTEGER PRIMARY KEY,name TEXT,description TEXT,logo TEXT); INSERT INTO tenants(id,name) VALUES(1,"Église A"),(2,"Église B");
 CREATE TABLE announcements(id INTEGER PRIMARY KEY,tenant_id INTEGER,title TEXT,description TEXT,category TEXT,image_url TEXT,action_url TEXT,starts_at TEXT,ends_at TEXT,display_order INTEGER,status TEXT,content_type TEXT DEFAULT "announcement");
 CREATE TABLE video_playlists(id INTEGER PRIMARY KEY,tenant_id INTEGER,title TEXT,description TEXT,status TEXT,display_order INTEGER);
 CREATE TABLE video_playlist_items(playlist_id INTEGER,video_id INTEGER,display_order INTEGER,PRIMARY KEY(playlist_id,video_id));
 CREATE TABLE youtube_channels(id INTEGER PRIMARY KEY,church_id INTEGER,is_active INTEGER,name TEXT);
 CREATE TABLE youtube_videos(id INTEGER PRIMARY KEY,channel_id INTEGER,title TEXT,thumbnail_url TEXT,published_at TEXT,duration INTEGER,broadcast_type TEXT,is_embeddable INTEGER,last_checked_at TEXT);
 CREATE TABLE church_contacts(tenant_id INTEGER PRIMARY KEY,address TEXT,email TEXT,phone TEXT,hours TEXT,website TEXT);
 CREATE TABLE donation_methods(id INTEGER PRIMARY KEY,tenant_id INTEGER,label TEXT,instructions TEXT,currency TEXT,is_active INTEGER,is_verified INTEGER);
 CREATE TABLE prayer_requests(id INTEGER PRIMARY KEY,tenant_id INTEGER,member_id INTEGER,name TEXT,phone TEXT,email TEXT,category TEXT,message TEXT,anonymous INTEGER,details TEXT,confidential_requested INTEGER,recontact_requested INTEGER,status TEXT DEFAULT "new",created_at TEXT DEFAULT CURRENT_TIMESTAMP,updated_at TEXT DEFAULT CURRENT_TIMESTAMP);
 CREATE TABLE donation_transactions(id INTEGER PRIMARY KEY,tenant_id INTEGER,reference TEXT,type TEXT,amount TEXT,currency TEXT,status TEXT,created_at TEXT);');
$r=new ClientFeaturesRepository($db);
$now=gmdate('Y-m-d H:i:s'); $past=gmdate('Y-m-d H:i:s',time()-86400); $future=gmdate('Y-m-d H:i:s',time()+86400);
$s=$db->prepare('INSERT INTO announcements(id,tenant_id,title,description,category,image_url,action_url,starts_at,ends_at,display_order,status) VALUES(?,?,?,?,?,?,?,?,?,?,?)');
$s->execute([1,1,'Active','Texte','Culte',null,null,$past,$future,0,'published']);
$s->execute([2,1,'Expired','Texte','Culte',null,null,$past,$past,0,'published']);
$s->execute([3,2,'Other','Texte','Culte',null,null,$past,$future,0,'published']);
$s->execute([4,1,'Draft','Texte','Culte',null,null,$past,$future,0,'draft']);
check(count($r->announcements(1))===1);
check($r->announcements(1)[0]['title']==='Active');

$db->exec('INSERT INTO youtube_channels VALUES(1,1,1,"A"),(2,2,1,"B");
 INSERT INTO youtube_videos VALUES(1,1,"Culte",NULL,"2026-01-01",100,"video",1,"2026-01-02"),
 (2,1,"Privée",NULL,"2026-01-01",100,"unavailable",0,"2026-01-02"),
 (3,2,"Autre",NULL,"2026-01-01",100,"video",1,"2026-01-02");
 INSERT INTO video_playlists VALUES(1,1,"Prédications",NULL,"published",0),(2,2,"Autre",NULL,"published",0);
 INSERT INTO video_playlist_items VALUES(1,1,0),(1,2,1),(2,3,0);');
$db->exec('UPDATE youtube_videos SET last_checked_at="'.gmdate('Y-m-d H:i:s').'"');
check(count($r->playlists(1))===1);
check((int)$r->playlists(1)[0]['video_count']===1);
check(count($r->playlistVideos(1,1))===1);
check($r->playlistVideos(1,2)===[]);
$r->setPlaylistVideos(1,1,[1,3]);
check($r->playlistItemIds(1,1)===[1]);

$db->exec('INSERT INTO church_contacts(tenant_id,address) VALUES(1,"Kinshasa")');
check($r->contact(1)['address']==='Kinshasa');
check(($r->contact(2)['address']??null)===null);
$r->createPrayer(1,['member_id'=>null,'name'=>'Jean Dupont','phone'=>'+243 123456789','email'=>null,'message'=>'Merci de prier pour ma famille','details'=>null,'confidential_requested'=>1,'recontact_requested'=>0]);
check(count($r->adminList('prayers',1))===1);
check((int)$r->adminList('prayers',1)[0]['confidential_requested']===1);
check((int)$r->adminList('prayers',1)[0]['recontact_requested']===0);
check($r->adminList('prayers',2)===[]);
check($r->updatePrayer(2,1,'closed')===0);
check($r->updatePrayer(1,1,'closed')===1);
check($r->deletePrayer(2,1)===0);
check($r->deletePrayer(1,1)===1);
echo "PASS client features tenant isolation, announcements, playlists, contact and prayers\n";
