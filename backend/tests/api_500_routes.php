<?php
declare(strict_types=1);

$database=tempnam(sys_get_temp_dir(),'smartdtm-api-');
if($database===false)throw new RuntimeException('TEMP_DB_FAILED');
$publicRoot=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-api-media-'.bin2hex(random_bytes(6));
$mediaDir=$publicRoot.'/uploads/replays/1/2026/11';mkdir($mediaDir,0755,true);
$mediaFile=$mediaDir.'/'.str_repeat('a',40).'.mp4';file_put_contents($mediaFile,'catalogue fixture');
putenv('SMARTDTM_VIDEO_PUBLIC_ROOT='.$publicRoot);
try{
    $db=new PDO('sqlite:'.$database);
    $db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
    $db->exec('CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,channel_id INTEGER,program_id INTEGER,slug TEXT,video_type TEXT,video_url TEXT,thumbnail TEXT,duration_seconds INTEGER,view_count INTEGER DEFAULT 0,published_at TEXT,status TEXT,original_language TEXT,download_allowed INTEGER,media_verified_at TEXT,rights_confirmed_at TEXT,available_until TEXT,deleted_at TEXT,encoding_status TEXT,output_file_bytes INTEGER,output_sha256 TEXT,media_version TEXT)');
    $db->exec('CREATE TABLE replay_translations(replay_id INTEGER,language_code TEXT,title TEXT,short_description TEXT)');
    $db->exec('CREATE TABLE channels(id INTEGER PRIMARY KEY,tenant_id INTEGER,name TEXT,slug TEXT,description TEXT,country_code TEXT,language TEXT,logo_url TEXT,stream_url TEXT,stream_type TEXT,source_type TEXT,availability_status TEXT,is_featured INTEGER,is_visible INTEGER,status TEXT,rights_status TEXT,category_id INTEGER,display_order INTEGER)');
    $db->exec('CREATE TABLE categories(id INTEGER PRIMARY KEY,tenant_id INTEGER,slug TEXT)');
    $db->exec('CREATE TABLE category_translations(category_id INTEGER,language_code TEXT,name TEXT)');
    $db->exec("INSERT INTO replays(id,tenant_id,slug,video_type,video_url,published_at,status,media_verified_at,rights_confirmed_at,download_allowed,encoding_status) VALUES(1,1,'original','mp4','/uploads/replays/1/2026/11/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.mp4','2026-01-01 00:00:00','published','2026-01-01 00:00:00','2026-01-01 00:00:00',0,'ready')");
    $db->exec("INSERT INTO replay_translations VALUES(1,'fr','Titre français','Description'),(1,'en','English title','Description')");
    $db->exec("INSERT INTO categories VALUES(9,2,'other-tenant')");
    $db->exec("INSERT INTO category_translations VALUES(9,'fr','Foreign category')");
    $db->exec("INSERT INTO channels VALUES(1,1,'SmartDTM','smartdtm','', 'CD','fr',NULL,'https://example.test/live.m3u8','hls','owned','online',0,1,'published','owned',9,0)");
    $db=null;

    $call=static function(string $uri,string $church='1')use($database):array {
        $pipes=[];
        $process=proc_open([PHP_BINARY,__DIR__.'/http_route_case.php',$database,$uri,$church],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes,null,null,['bypass_shell'=>true]);
        if(!is_resource($process))throw new RuntimeException('ROUTE_PROCESS_FAILED');
        fclose($pipes[0]);$body=stream_get_contents($pipes[1]);fclose($pipes[1]);$error=stream_get_contents($pipes[2]);fclose($pipes[2]);
        $code=proc_close($process);
        if($code!==0||trim((string)$error)!=='')throw new RuntimeException("$uri emitted warning/error: ".$error);
        $json=json_decode((string)$body,true);
        if(!is_array($json)||json_last_error()!==JSON_ERROR_NONE)throw new RuntimeException("$uri did not return clean JSON: ".$body);
        return $json;
    };

    if(($call('/api/v1/health')['data']['database']??false)!==true)throw new RuntimeException('Health failed');
    foreach(['/api/v1/replays','/api/v1/replays?language=fr','/api/v1/replays?language=ru','/api/v1/replays?language%5B%5D=fr'] as $uri){
        $result=$call($uri);
        if(($result['data'][0]['title']??null)!=='Titre français')throw new RuntimeException("Language fallback failed for $uri");
    }
    if(($call('/api/v1/replays?language=en')['data'][0]['title']??null)!=='English title')throw new RuntimeException('English translation failed');
    if(count($call('/api/v1/replays?tenant_id=2')['data'])!==1)throw new RuntimeException('Client overrode configured church');
    foreach(['/api/v1/channels','/api/v1/channels?language=fr'] as $uri){
        $result=$call($uri);
        if(count($result['data']??[])!==1||($result['data'][0]['category_name']??null)!==null)throw new RuntimeException("Channel list or tenant isolation failed for $uri");
    }
    if(count($call('/api/v1/channels?tenant_id=2')['data'])!==1)throw new RuntimeException('Client overrode configured channel scope');
    if(($call('/api/v1/replays','0')['error']['code']??null)!=='CHURCH_NOT_CONFIGURED')throw new RuntimeException('Unconfigured church did not fail closed');
    if(($call('/api/v1/channels?language%5B%5D=fr')['error']['code']??null)!=='VALIDATION_ERROR')throw new RuntimeException('Invalid channel language was accepted');
    echo "PASS HTTP route logic: health, language fallback, configured church isolation and fail-closed scope\n";
}finally{if(is_file($database))unlink($database);unlink($mediaFile);rmdir($mediaDir);rmdir($publicRoot.'/uploads/replays/1/2026');rmdir($publicRoot.'/uploads/replays/1');rmdir($publicRoot.'/uploads/replays');rmdir($publicRoot.'/uploads');rmdir($publicRoot);}
