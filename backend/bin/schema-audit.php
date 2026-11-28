<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';
$db=Chbp\Services\Database::connect($config);
$requirements=[
 'channels'=>['name','stream_url','stream_type','is_visible','stream_status','last_heartbeat_at'],
 'programs'=>['presenter','timezone','deleted_at','status'],
 'replays'=>['program_id','video_url','deleted_at','status'],
 'users'=>['status','failed_login_count','locked_until'],
 'audit_logs'=>['action','created_at'],
];
$failures=0;
foreach($requirements as $table=>$columns){
 $s=$db->prepare('SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=:table');$s->execute(['table'=>$table]);$actual=$s->fetchAll(PDO::FETCH_COLUMN);
 if(!$actual){echo "FAIL table manquante: {$table}\n";$failures++;continue;}
 foreach($columns as $column){$ok=in_array($column,$actual,true);echo($ok?'OK  ':'FAIL')." {$table}.{$column}\n";if(!$ok)$failures++;}
}
foreach(['SELECT COUNT(*) FROM programs WHERE deleted_at IS NULL','SELECT COUNT(*) FROM replays WHERE deleted_at IS NULL','SELECT COUNT(*) FROM channels WHERE is_visible=1'] as $sql){try{$db->query($sql);echo "OK   requête: {$sql}\n";}catch(Throwable){echo "FAIL requête: {$sql}\n";$failures++;}}
echo $failures?"Schéma incomplet: {$failures} problème(s). Exécutez php bin/migrate.php\n":"Schéma compatible avec les API auditées.\n";
exit($failures?1:0);
