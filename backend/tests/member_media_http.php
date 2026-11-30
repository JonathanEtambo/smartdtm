<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
if(PHP_SAPI!=='cli')exit(1);
$root=sys_get_temp_dir().'/smartdtm-media-test-'.bin2hex(random_bytes(5));
mkdir($root,0700,true);
$protected=$root.'/protected/uploads/replays/1/2026/11';
mkdir($protected,0700,true);
file_put_contents($protected.'/'.str_repeat('a',40).'.mp4','0123456789');
$db=new PDO('sqlite:'.$root.'/fixture.sqlite');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE smartdtm_members(id INTEGER PRIMARY KEY, tenant_id INTEGER,email TEXT,display_name TEXT,status TEXT);
CREATE TABLE smartdtm_member_tokens(member_id INTEGER,token_hash TEXT,expires_at TEXT,revoked_at TEXT);
CREATE TABLE replays(id INTEGER PRIMARY KEY,tenant_id INTEGER,video_url TEXT,download_allowed INTEGER,output_file_bytes INTEGER,status TEXT,published_at TEXT,available_until TEXT,encoding_status TEXT,video_type TEXT,media_verified_at TEXT,rights_confirmed_at TEXT,deleted_at TEXT);
CREATE TABLE tenants(id INTEGER PRIMARY KEY,name TEXT,description TEXT,logo TEXT);
CREATE TABLE church_contacts(tenant_id INTEGER,address TEXT,email TEXT,phone TEXT,hours TEXT,website TEXT);
CREATE TABLE prayer_requests(id INTEGER PRIMARY KEY,tenant_id INTEGER,member_id INTEGER,name TEXT,phone TEXT,email TEXT,category TEXT,message TEXT,anonymous INTEGER,details TEXT,confidential_requested INTEGER,recontact_requested INTEGER);');
$token=str_repeat('b',64);
$signer=new Chbp\Services\GuestMediaGrant(str_repeat('d',64));
$scope=$signer->issue(1,1,false,60)['access_token'];
if(!$signer->permits($scope,1,1,false)||$signer->permits($scope,2,1,false)||$signer->permits($scope,1,2,false)||$signer->permits($scope,1,1,true))throw new RuntimeException('Guest grant scope failed');
if($signer->permits($signer->issue(1,1,false,-1)['access_token'],1,1,false))throw new RuntimeException('Expired guest grant accepted');
$db->prepare('INSERT INTO smartdtm_members VALUES(1,1,"member@example.test","Test","active")')->execute();
$db->prepare('INSERT INTO smartdtm_member_tokens VALUES(1,:hash,:expires,NULL)')->execute(['hash'=>hash('sha256',$token),'expires'=>gmdate('Y-m-d H:i:s',time()+3600)]);
$db->prepare('INSERT INTO replays VALUES(1,1,:url,0,10,"published",NULL,NULL,"ready","mp4",:now,:now,NULL)')->execute(['url'=>'/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4','now'=>gmdate('Y-m-d H:i:s')]);
$db->exec('INSERT INTO tenants VALUES(1,"Eglise DTM",NULL,NULL)');
$db=null;
$socket=stream_socket_server('tcp://127.0.0.1:0',$error,$message);
if(!$socket)throw new RuntimeException($message);
$address=stream_socket_get_name($socket,false);fclose($socket);
$port=(int)substr($address,strrpos($address,':')+1);
$command=[PHP_BINARY,'-S','127.0.0.1:'.$port,__DIR__.'/fixtures/member_media_router.php'];
putenv('SMARTDTM_MEDIA_TEST_ROOT='.$root);
putenv('SMARTDTM_MEDIA_TEST_RUN_ID='.bin2hex(random_bytes(8)));
$process=proc_open($command,[0=>['pipe','r'],1=>['file',$root.'/server.out','w'],2=>['file',$root.'/server.err','w']],$pipes);
if(!is_resource($process))throw new RuntimeException('PHP server did not start');
fclose($pipes[0]);
try {
    $base='http://127.0.0.1:'.$port.'/api/v1/media/replays/1/';
    $request=static function(string $path,array $headers=[],string $method='GET',string $content='')use($base):array {
        $context=stream_context_create(['http'=>['method'=>$method,'header'=>implode("\r\n",$headers),'content'=>$content,'ignore_errors'=>true,'timeout'=>3]]);
        set_error_handler(static function(int $severity,string $message):never { throw new RuntimeException($message); });
        try{$body=file_get_contents(str_starts_with($path,'/')?preg_replace('#/api/v1/media/replays/1/$#','',$base).$path:$base.$path,false,$context);}
        finally{restore_error_handler();}
        $response=$http_response_header??[];
        return [(int)preg_replace('/^HTTP\/\S+ (\d+).*$/','$1',$response[0]??'0'),$body,$response];
    };
    $last='no response';
    for($i=0;$i<30;$i++){usleep(100000);try{$r=$request('stream');$last='HTTP '.$r[0].' '.substr((string)$r[1],0,120);if($r[0]===401)break;}catch(Throwable $e){$last=$e->getMessage();}}
    if(($r[0]??0)!==401)throw new RuntimeException('Anonymous media not rejected: '.$last.' '.file_get_contents($root.'/server.err'));
    [$status,$body]=$request('stream',['Authorization: Bearer '.$token]);
    if($status!==200||$body!=='0123456789')throw new RuntimeException('Authorized stream failed');
    [$status,$body,$headers]=$request('stream',['Authorization: Bearer '.$token,'Range: bytes=3-5']);
    if($status!==206||$body!=='345'||!str_contains(strtolower(implode(' ', $headers)),'content-range: bytes 3-5/10'))throw new RuntimeException('Range failed');
    [$status]=$request('download',['Authorization: Bearer '.$token]);
    if($status!==403)throw new RuntimeException('Forbidden download accepted');
    [$status]=$request('stream',['Authorization: Bearer '.str_repeat('c',64)]);
    if($status!==401)throw new RuntimeException('Invalid token accepted');
    [$status,$body]=$request('guest-access',['Content-Type: application/json'],'POST','{"action":"stream"}');
    $guest=json_decode($body,true)['data']['access_token']??'';
    if($status!==200||!preg_match('/^[a-f0-9]{106}$/D',$guest))throw new RuntimeException('Guest grant failed: '.$body);
    [$status,$body]=$request('stream',['Authorization: Bearer '.$guest,'Range: bytes=3-5']);
    if($status!==206||$body!=='345')throw new RuntimeException('Guest Range failed');
    [$status,$body]=$request('stream',['Authorization: Bearer '.$guest],'HEAD');
    if($status!==200||$body!=='')throw new RuntimeException('Guest HEAD failed');
    [$status]=$request('download',['Authorization: Bearer '.$guest]);
    if($status!==401)throw new RuntimeException('Stream grant accepted for download');
    [$status]=$request('guest-access',['Content-Type: application/json'],'POST','{"action":"download"}');
    if($status!==403)throw new RuntimeException('Guest download flag bypassed');
    $change=new PDO('sqlite:'.$root.'/fixture.sqlite');
    $change->exec('UPDATE replays SET download_allowed=1 WHERE id=1');$change=null;
    [$status,$body]=$request('guest-access',['Content-Type: application/json'],'POST','{"action":"download"}');
    $downloadGrant=json_decode($body,true)['data']['access_token']??'';
    if($status!==200||!preg_match('/^[a-f0-9]{106}$/D',$downloadGrant))throw new RuntimeException('Permitted download grant failed');
    [$status,$body]=$request('download',['Authorization: Bearer '.$downloadGrant,'Range: bytes=0-3']);
    if($status!==206||$body!=='0123')throw new RuntimeException('Permitted guest download failed');
    $prayer='{"first_name":"Jean","last_name":"Test","phone":"+243 123456789","message":"Merci de prier pour ma famille.","member_id":999}';
    [$status]=$request('/api/v1/prayer-requests',['Content-Type: application/json'],'POST',$prayer);
    if($status!==401)throw new RuntimeException('Anonymous prayer accepted');
    [$status,$body]=$request('/api/v1/prayer-requests',['Content-Type: application/json','Authorization: Bearer '.$token],'POST',$prayer);
    if($status!==201)throw new RuntimeException('Authenticated prayer failed: '.$body);
    $check=new PDO('sqlite:'.$root.'/fixture.sqlite');
    if((int)$check->query('SELECT member_id FROM prayer_requests LIMIT 1')->fetchColumn()!==1)throw new RuntimeException('Prayer missing authenticated member');
    $check=null;
    echo "member_media_http: member, guest grant, Range, download rights and prayer identity OK\n";
} finally {
    proc_terminate($process);proc_close($process);
    foreach(new RecursiveIteratorIterator(new RecursiveDirectoryIterator($root,FilesystemIterator::SKIP_DOTS),RecursiveIteratorIterator::CHILD_FIRST) as $entry){$entry->isDir()?rmdir($entry->getPathname()):unlink($entry->getPathname());}
    rmdir($root);
}
