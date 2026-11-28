<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE tenants(id INTEGER PRIMARY KEY,timezone TEXT); INSERT INTO tenants VALUES(1,"Africa/Kinshasa"); CREATE TABLE programs(id INTEGER PRIMARY KEY,tenant_id INTEGER,channel_id INTEGER,category_id INTEGER,start_at TEXT,end_at TEXT,timezone TEXT,status TEXT,deleted_at TEXT,venue TEXT,youtube_video_id TEXT); CREATE TABLE program_translations(program_id INTEGER,language_code TEXT,title TEXT,description TEXT)');
$future=(new DateTimeImmutable('+1 day',new DateTimeZone('Africa/Kinshasa')))->format('Y-m-d H:i:s');
$insert=$db->prepare('INSERT INTO programs(id,tenant_id,channel_id,start_at,end_at,timezone,status) VALUES(?,?,NULL,?,?,"Africa/Kinshasa",?)');
foreach([[1,1,'published'],[2,1,'draft'],[3,1,'cancelled'],[4,2,'published']] as [$id,$tenant,$status]){$insert->execute([$id,$tenant,$future,$future,$status]);$db->exec("INSERT INTO program_translations VALUES($id,'fr','Programme $id','Description $id')");}
$repo=new Chbp\Repositories\ContentRepository($db);
$items=$repo->programs(1,['upcoming'=>1]);
if(count($items)!==1||$items[0]['title']!=='Programme 1'||$items[0]['channel_id']!==null)throw new RuntimeException('Public program filter failed');
if($repo->find('programs',1,2)!==null||$repo->find('programs',1,4)!==null)throw new RuntimeException('Draft or foreign program leaked');
if(($repo->find('programs',1,1)['title']??'')!=='Programme 1')throw new RuntimeException('Published program detail failed');
echo "PASS public programs: published without channel, draft and tenant isolation\n";
