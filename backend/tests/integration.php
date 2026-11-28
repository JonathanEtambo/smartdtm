<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';
$db=Chbp\Services\Database::connect($config);$db->beginTransaction();$passed=0;$failed=0;
$assert=static function(bool $condition,string $label)use(&$passed,&$failed):void{echo($condition?'PASS':'FAIL')." {$label}\n";$condition?$passed++:$failed++;};
try{
 $slug='audit-'.bin2hex(random_bytes(4));
 $s=$db->prepare('INSERT INTO channels(tenant_id,slug,name,short_name,description,default_language,status,production_hls_url,stream_url,stream_type,is_visible,stream_status,timezone,display_order) VALUES(1,:slug,"CHBP Audit","Audit","Test transactionnel","fr","published",:url,:url2,"hls",1,"offline","Africa/Kinshasa",999)');$url='https://live.fermekilo6.com/'.$slug.'/index.m3u8';$s->execute(['slug'=>$slug,'url'=>$url,'url2'=>$url]);$channelId=(int)$db->lastInsertId();
 $assert($channelId>0,'création transactionnelle d’une chaîne');
 $service=new Chbp\Services\ChannelStreamingService($db,['heartbeat_token'=>'integration-secret','allowed_hosts'=>['live.fermekilo6.com'],'offline_seconds'=>120,'tenant_id'=>1]);
 $assert(($service->publicFind(1,$slug)['slug']??null)===$slug,'chaîne visible dans API publique');
 $start=(new DateTimeImmutable('+1 hour'))->format('Y-m-d H:i:s');$end=(new DateTimeImmutable('+2 hours'))->format('Y-m-d H:i:s');
 $s=$db->prepare('INSERT INTO programs(tenant_id,channel_id,start_at,end_at,status,timezone,presenter,deleted_at) VALUES(1,:channel,:start,:end,"scheduled","Africa/Kinshasa","Présentateur audit",NULL)');$s->execute(['channel'=>$channelId,'start'=>$start,'end'=>$end]);$programId=(int)$db->lastInsertId();$db->prepare('INSERT INTO program_translations(program_id,language_code,title,description) VALUES(:id,"fr","Journal de test","Programme transactionnel")')->execute(['id'=>$programId]);
 $assert($programId>0,'création transactionnelle d’un programme');
 $assert((new Chbp\Services\ScheduleService($db))->hasConflict(1,$channelId,$start,$end),'détection d’un conflit horaire');
 $s=$db->prepare('INSERT INTO replays(tenant_id,channel_id,program_id,slug,video_type,video_url,status,original_language,deleted_at) VALUES(1,:channel,:program,:slug,"mp4","https://example.com/audit.mp4","published","fr",NULL)');$s->execute(['channel'=>$channelId,'program'=>$programId,'slug'=>$slug]);$replayId=(int)$db->lastInsertId();$db->prepare('INSERT INTO replay_translations(replay_id,language_code,title,short_description) VALUES(:id,"fr","Rediffusion de test","Test transactionnel")')->execute(['id'=>$replayId]);
 $assert(count($service->channelReplays(1,$slug))===1,'rediffusion publiée dans API');
 $heartbeat=$service->heartbeat('integration-secret',['channel_slug'=>$slug,'status'=>'online','stream_url'=>$url]);$assert($heartbeat['status']==='online','heartbeat authentifié');
 try{$service->heartbeat('wrong-token',['channel_slug'=>$slug,'status'=>'online','stream_url'=>$url]);$unauthorized=false;}catch(DomainException){$unauthorized=true;}$assert($unauthorized,'heartbeat refuse un token invalide');
}finally{$db->rollBack();}
echo "{$passed} intégrations réussies, {$failed} échec(s)\n";exit($failed?1:0);
