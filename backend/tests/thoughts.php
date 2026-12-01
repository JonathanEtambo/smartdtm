<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Services\ThoughtsService;
$db=new PDO('sqlite::memory:');$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn()=>gmdate('Y-m-d H:i:s'));
$db->sqliteCreateFunction('FIELD',static fn($value,$first,$second)=>$value===$first?1:($value===$second?2:0),3);
$db->exec('CREATE TABLE smartdtm_members(id INTEGER PRIMARY KEY,tenant_id INTEGER,status TEXT,thoughts_role TEXT,thoughts_publish_enabled INTEGER,display_name TEXT,photo_url TEXT); CREATE TABLE announcements(id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,title TEXT,description TEXT,category TEXT,image_url TEXT,starts_at TEXT,ends_at TEXT,status TEXT,content_type TEXT,author_member_id INTEGER,scripture_reference TEXT,author_public_consent INTEGER,created_at TEXT DEFAULT CURRENT_TIMESTAMP)');
$db->exec("INSERT INTO smartdtm_members VALUES(1,1,'active','member',0,'Lecteur',NULL),(2,1,'active','pastor',1,'Pasteur',NULL),(3,1,'active','leader',1,'Responsable',NULL),(4,2,'active','pastor',1,'Autre église',NULL)");
$service=new ThoughtsService($db);
$check=static function(bool $ok,string $message):void{if(!$ok)throw new RuntimeException($message);};
$check(!$service->mayPublish(1,1),'Ordinary member must not publish');
$check($service->mayPublish(1,2),'Authorized pastor must publish');
$check(!$service->mayPublish(1,4),'Tenant isolation failed');
$now=new DateTimeImmutable('2026-12-01 20:30:00',new DateTimeZone('UTC'));
[$dailyStart,$dailyEnd]=ThoughtsService::period('thought_day',$now);
$check($dailyStart==='2026-12-01 20:30:00'&&$dailyEnd==='2026-12-01 23:00:00','Kinshasa daily boundary wrong');
[$weeklyStart,$weeklyEnd]=ThoughtsService::period('thought_week',$now);
$check($weeklyStart==='2026-12-01 20:30:00'&&$weeklyEnd==='2026-12-06 23:00:00','Kinshasa weekly boundary wrong');
$data=['title'=>'Pensée','description'=>'Un texte de test','type'=>'thought_day','scripture'=>null,'image'=>null,'starts'=>gmdate('Y-m-d H:i:s',time()-60),'ends'=>gmdate('Y-m-d H:i:s',time()+3600),'status'=>'published','consent'=>1];
try{$service->save(1,1,null,$data);throw new RuntimeException('Ordinary member published');}catch(DomainException){}
$id=$service->save(1,2,null,$data);
$check(count($service->active(1))===1,'Published thought missing');
$check(count($service->active(2))===0,'Thought leaked to another tenant');
try{$service->save(1,3,$id,$data);throw new RuntimeException('Another author edited thought');}catch(DomainException){}
$data['status']='disabled';$service->save(1,2,$id,$data);
$check(count($service->active(1))===0,'Disabled thought remains public');
echo "thoughts: tenant, authorization, author, lifecycle and Kinshasa periods OK\n";
