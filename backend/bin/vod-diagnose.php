<?php
declare(strict_types=1);
// Read-only. Run inside an authorized SmartDTM deployment, never as a migration.
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';
$listChurches=($argv[1]??'')==='--list-churches';
$tenant=$listChurches?0:(int)($argv[1]??($config['church_tenant_id']??0));
$result=['environment'=>$config['environment'],'app_url'=>$config['url'],'vod_site_url'=>$config['vod']['site_url']??null,'configured_church_tenant_id'=>(int)($config['church_tenant_id']??0),'tenant_id'=>$tenant,'database'=>null,'checks'=>[]];
$result['checks']['php_upload']=['sapi'=>PHP_SAPI,'php_ini'=>php_ini_loaded_file()?:null,'upload_tmp_dir'=>(string)ini_get('upload_tmp_dir')?:sys_get_temp_dir(),'upload_max_filesize'=>ini_get('upload_max_filesize'),'post_max_size'=>ini_get('post_max_size'),'file_uploads'=>ini_get('file_uploads')];
if($tenant<1&&!$listChurches){$result['checks']['church_scope']=['ok'=>false,'reason'=>'Provide a verified tenant ID or use --list-churches'];echo json_encode($result,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES)."\n";exit(2);}
try{$db=Chbp\Services\Database::connect($config);$result['database']=(string)$db->query('SELECT DATABASE()')->fetchColumn();}
catch(Throwable $e){$result['checks']['database_connect']=['ok'=>false,'reason'=>$e->getMessage()==='DATABASE_NOT_CONFIGURED'?'DATABASE_NOT_CONFIGURED':'DATABASE_UNAVAILABLE','sqlstate'=>$e instanceof PDOException?(string)$e->getCode():null,'driver_code'=>$e instanceof PDOException?(int)($e->errorInfo[1]??0):null];echo json_encode($result,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES)."\n";exit(1);}
$result['checks']['database_connect']=['ok'=>true];
try{$result['checks']['church_candidates']=$db->query('SELECT id,name FROM tenants ORDER BY id LIMIT 50')->fetchAll(PDO::FETCH_ASSOC);}catch(Throwable $e){$result['checks']['church_candidates']=['error'=>get_debug_type($e)];}
if($listChurches){echo json_encode($result,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES)."\n";exit(0);}
$required=[
    'programs'=>['id','tenant_id','channel_id','start_at','end_at','timezone','status','venue','youtube_video_id'],
    'program_translations'=>['program_id','language_code','title','description'],
    'replays'=>['id','tenant_id','channel_id','video_type','video_url','status','published_at','available_until','deleted_at','media_verified_at','rights_confirmed_at','download_allowed','original_storage_key','original_format','original_file_bytes','requested_status','encoding_status','encoding_error','output_file_bytes','output_sha256','media_version','encoded_at'],
    'replay_translations'=>['replay_id','language_code','title'],
    'smartdtm_vod_playlists'=>['id','tenant_id','status','display_order'],
    'smartdtm_vod_playlist_items'=>['playlist_id','tenant_id','replay_id','display_order'],
    'channels'=>['id','tenant_id','status','rights_status','is_visible','deleted_at'],
    'youtube_channels'=>['id','last_synced_at','last_error'],
    'youtube_sync_logs'=>['id','action','started_at','ended_at','errors'],
];
$required['video_lifecycle']=['encoding_queued_at','encoding_started_at','encoding_finished_at'];
foreach($required as $table=>$columns){
    try{$actual=$table==='video_lifecycle'?'replays':$table;$s=$db->prepare('SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=:table');$s->execute(['table'=>$actual]);$found=$s->fetchAll(PDO::FETCH_COLUMN);$missing=array_values(array_diff($columns,$found));$result['checks']['schema_'.$table]=['ok'=>$missing===[],'missing_columns'=>$missing];}
    catch(Throwable $e){$result['checks']['schema_'.$table]=['ok'=>false,'sqlstate'=>(string)$e->getCode()];}
}
foreach(['replays','channels','smartdtm_vod_playlists'] as $table){
    try{$db->query('SELECT id FROM '.$table.' LIMIT 1');$result['checks']['select_'.$table]=['ok'=>true];}
    catch(Throwable $e){$result['checks']['select_'.$table]=['ok'=>false,'sqlstate'=>(string)$e->getCode()];}
}
$public=(string)($config['vod']['public_root']??dirname(__DIR__).'/public');
$uploads=rtrim($public,'/\\').'/uploads/replays';
$result['checks']['uploads_directory']=['exists'=>is_dir($uploads),'readable'=>is_readable($uploads),'writable'=>is_writable($uploads)];
$delivery=(string)($config['vod']['protected_root']??dirname(__DIR__).'/storage/private/video-delivery');
$shareKey=(string)($config['vod']['share_key']??'');
$result['checks']['media_access']=['secure_media'=>(bool)($config['vod']['secure_media']??false),
    'share_key_configured'=>preg_match('/^[a-f0-9]{64}$/iD',$shareKey)===1,
    'protected_root_configured'=>isset($config['vod']['protected_root'])&&is_string($config['vod']['protected_root'])&&$config['vod']['protected_root']!=='',
    'protected_root'=>$delivery,'protected_root_exists'=>is_dir($delivery),
    'protected_root_readable'=>is_readable($delivery)];
$private=(string)($config['vod']['private_root']??dirname(__DIR__).'/storage/private/video-intake');
$result['checks']['video_worker']=['proc_open_available'=>function_exists('proc_open'),'private_root'=>$private,'private_root_resolved'=>realpath($private)?:null,'public_root'=>$public,'public_root_resolved'=>realpath($public)?:null,'private_root_exists'=>is_dir($private),'private_root_readable'=>is_readable($private),'private_root_writable'=>is_writable($private),'public_root_exists'=>is_dir($public),'public_root_writable'=>is_writable($public),'ffprobe_configured'=>(string)($config['vod']['ffprobe_bin']??'ffprobe'),'ffmpeg_configured'=>(string)($config['vod']['ffmpeg_bin']??'ffmpeg')];
$heartbeat=rtrim($private,'/\\').DIRECTORY_SEPARATOR.'.video-worker-last-run';
$result['checks']['video_worker']['last_run']=is_file($heartbeat)&&is_readable($heartbeat)?trim((string)file_get_contents($heartbeat,false,null,0,100)):null;
$binaryVersion=static function(string $binary):array {
    if(!function_exists('proc_open'))return ['available'=>false,'reason'=>'proc_open_disabled'];
    try{$pipes=[];set_error_handler(static fn():bool=>true);try{$process=proc_open([$binary,'-version'],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes,null,null,['bypass_shell'=>true]);}finally{restore_error_handler();}if(!is_resource($process))return ['available'=>false,'reason'=>'start_failed'];fclose($pipes[0]);$line=fgets($pipes[1],256);fclose($pipes[1]);$error=stream_get_contents($pipes[2],256);fclose($pipes[2]);$code=proc_close($process);return ['available'=>$code===0,'version'=>$code===0?trim((string)$line):null,'reason'=>$code===0?null:'exit_'.$code,'stderr'=>$code===0?null:trim((string)$error)];}
    catch(Throwable $e){return ['available'=>false,'reason'=>get_debug_type($e)];}
};
$result['checks']['ffprobe']=$binaryVersion((string)($config['vod']['ffprobe_bin']??'ffprobe'));
$result['checks']['ffmpeg']=$binaryVersion((string)($config['vod']['ffmpeg_bin']??'ffmpeg'));
if(($result['checks']['schema_replays']['ok']??false)===true){
    $lifecycle=($result['checks']['schema_video_lifecycle']['ok']??false)===true?',encoding_queued_at,encoding_started_at,encoding_finished_at':'';
    $rows=$db->query('SELECT id,tenant_id,channel_id,video_type,video_url,download_allowed,status,encoding_status,encoding_error,published_at,available_until,deleted_at,media_verified_at,rights_confirmed_at,original_storage_key,original_file_bytes,output_file_bytes,output_sha256,media_version'.$lifecycle.' FROM replays ORDER BY id DESC LIMIT 50')->fetchAll();
    foreach($rows as $row){
        $url=(string)$row['video_url'];$local=str_starts_with($url,'/uploads/replays/')||str_starts_with($url,'uploads/replays/');
        $relative='/'.ltrim($url,'/');
        $reasons=[];
        if((int)$row['tenant_id']!==$tenant)$reasons[]='different_tenant';
        if($row['status']!=='published')$reasons[]='not_published';
        if($row['encoding_status']!=='ready')$reasons[]='encoding_not_ready';
        if($row['deleted_at']!==null)$reasons[]='deleted';
        if($row['media_verified_at']===null)$reasons[]='media_unverified';
        if($row['rights_confirmed_at']===null)$reasons[]='rights_unconfirmed';
        if($row['published_at']!==null&&$row['published_at']>gmdate('Y-m-d H:i:s'))$reasons[]='publication_future';
        if($row['available_until']!==null&&$row['available_until']<=gmdate('Y-m-d H:i:s'))$reasons[]='expired';
        if(!$local&&parse_url($url,PHP_URL_HOST)!==parse_url((string)($config['vod']['site_url']??''),PHP_URL_HOST))$reasons[]='unapproved_origin';
        $key=(string)($row['original_storage_key']??'');$safeKey=preg_match('#^'.preg_quote((string)(int)$row['tenant_id'],'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.(mp4|mov|mkv|avi|webm)$#D',$key)===1;
        $original=$safeKey?rtrim($private,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$key):null;
        $protectedFile=$local&&preg_match('#^/uploads/replays/'.preg_quote((string)(int)$row['tenant_id'],'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.mp4$#D',$relative)===1?rtrim($delivery,'/\\').$relative:null;
        $result['checks']['recent_media'][]=['id'=>(int)$row['id'],'tenant_id'=>(int)$row['tenant_id'],'channel_id'=>(int)$row['channel_id'],'type'=>$row['video_type'],'host'=>$local?'local':(parse_url($url,PHP_URL_HOST)?:null),'local_file_exists'=>$local?is_file(rtrim($public,'/\\').$relative):null,'protected_file_exists'=>$protectedFile!==null?is_file($protectedFile):false,'download_allowed'=>(bool)$row['download_allowed'],'original_file_present'=>!empty($key),'original_file_exists'=>$original!==null?is_file($original):false,'original_file_readable'=>$original!==null&&is_file($original)?is_readable($original):false,'original_file_bytes_on_disk'=>$original!==null&&is_file($original)?filesize($original):null,'original_bytes'=>$row['original_file_bytes'],'status'=>$row['status'],'encoding_status'=>$row['encoding_status'],'encoding_error'=>$row['encoding_error'],'encoding_queued_at'=>$row['encoding_queued_at']??null,'encoding_started_at'=>$row['encoding_started_at']??null,'encoding_finished_at'=>$row['encoding_finished_at']??null,'output_bytes'=>$row['output_file_bytes'],'sha256_present'=>!empty($row['output_sha256']),'media_version_present'=>!empty($row['media_version']),'catalogue_exclusion_reasons'=>$reasons];
    }
}
if(($result['checks']['schema_youtube_channels']['ok']??false)===true){
    $s=$db->query('SELECT id,church_id,last_synced_at,last_error FROM youtube_channels WHERE is_active=1 ORDER BY id LIMIT 30');
    foreach($s->fetchAll() as $row)$result['checks']['youtube_channels'][]=['id'=>(int)$row['id'],'church_id'=>(int)$row['church_id'],'last_synced_at'=>$row['last_synced_at'],'last_error_code'=>$row['last_error']];
}
if(($result['checks']['schema_youtube_sync_logs']['ok']??false)===true){
    $s=$db->query('SELECT action,started_at,ended_at,errors FROM youtube_sync_logs ORDER BY id DESC LIMIT 5');
    foreach($s->fetchAll() as $row)$result['checks']['youtube_recent_runs'][]=['action'=>$row['action'],'started_at'=>$row['started_at'],'ended_at'=>$row['ended_at'],'has_error'=>!empty($row['errors'])];
}
echo json_encode($result,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES)."\n";
