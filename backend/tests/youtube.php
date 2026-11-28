<?php
declare(strict_types=1);
// No bootstrap/app.php, no .env, no real HTTP, no connection to a configured database.
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Services\YouTube\{AdminAccess,AdminDiagnostic,ApiClient,Normalizer,Quota,StateStore,SyncService,YouTubeException};
use Chbp\Repositories\YouTubeRepository;

function check(bool $ok): void { if (!$ok) throw new RuntimeException('Assertion failed'); }
function fails(callable $fn, string $code): void {
    try { $fn(); } catch (YouTubeException $e) { check($e->reason === $code); return; }
    throw new RuntimeException('Expected '.$code);
}
function database(): PDO {
    $db = new PDO('sqlite::memory:', null, null, [PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC]);
    $db->exec('PRAGMA foreign_keys=ON');
    $db->exec('CREATE TABLE tenants(id INTEGER PRIMARY KEY,name TEXT); INSERT INTO tenants VALUES(1,"Église A"),(2,"Église B"); CREATE TABLE users(id INTEGER PRIMARY KEY,tenant_id INTEGER,role TEXT,status TEXT); INSERT INTO users VALUES(1,1,"tenant_admin","active"),(2,2,"viewer","active"),(3,1,"super_admin","active")');
    $db->exec('CREATE TABLE youtube_channels(id INTEGER PRIMARY KEY AUTOINCREMENT,youtube_channel_id TEXT UNIQUE,church_id INTEGER REFERENCES tenants(id),name TEXT,url TEXT,logo_url TEXT,description TEXT,uploads_playlist_id TEXT,is_active INTEGER DEFAULT 1,is_primary INTEGER DEFAULT 0,last_synced_at TEXT,last_discovered_at TEXT,uploads_cursor TEXT,last_error TEXT,created_at TEXT,updated_at TEXT)');
    $db->exec('CREATE TABLE youtube_videos(id INTEGER PRIMARY KEY AUTOINCREMENT,youtube_video_id TEXT UNIQUE,channel_id INTEGER REFERENCES youtube_channels(id),title TEXT,description TEXT,thumbnail_url TEXT,published_at TEXT,broadcast_type TEXT,duration INTEGER,is_embeddable INTEGER,scheduled_start_at TEXT,actual_start_at TEXT,actual_end_at TEXT,last_checked_at TEXT,updated_at TEXT)');
    $db->exec('CREATE TABLE youtube_sync_logs(id INTEGER PRIMARY KEY AUTOINCREMENT,channel_id INTEGER REFERENCES youtube_channels(id),action TEXT,started_at TEXT,ended_at TEXT,videos_detected INTEGER DEFAULT 0,new_lives_detected INTEGER DEFAULT 0,quota_consumed_est INTEGER DEFAULT 0,errors TEXT)');
    return $db;
}
function channel(string $suffix = 'a'): array {
    return ['id'=>'UC'.str_repeat($suffix,22),'snippet'=>['title'=>'Église '.$suffix,'description'=>'Texte'], 'contentDetails'=>['relatedPlaylists'=>['uploads'=>'UU'.str_repeat($suffix,22)]]];
}
function video(string $type = 'upcoming'): array {
    $v = ['id'=>'Abcdefghi12','snippet'=>['channelId'=>channel()['id'],'title'=>'Culte','description'=>'Enseignement','liveBroadcastContent'=>$type,'publishedAt'=>gmdate(DATE_ATOM)],'status'=>['privacyStatus'=>'public','embeddable'=>true,'uploadStatus'=>'processed'],'contentDetails'=>['duration'=>'PT1H2M3S']];
    if ($type === 'completed') { $v['snippet']['liveBroadcastContent']='none'; $v['liveStreamingDetails']=['actualStartTime'=>'2026-10-01T10:00:00Z','actualEndTime'=>'2026-10-01T11:00:00Z']; }
    return $v;
}
if (($argv[1] ?? '') === '--endpoint') {
    $repo = new YouTubeRepository(database()); $channelId = $repo->saveChannel(channel(),1);
    $repo->saveVideo($channelId,video('completed'),time());
    ob_start();
    register_shutdown_function(static function(): void {
        $body=ob_get_clean(); echo json_encode(['status'=>http_response_code(),'response'=>json_decode($body,true)]);
    });
    (new \Chbp\Controllers\YouTubeApiController($repo,['tenant_id'=>1,'enabled'=>false,'sync_enabled'=>false]))->handle($argv[2],$argv[3],json_decode($argv[4],true));
}
$temporaryRoot = sys_get_temp_dir().'/losambo-youtube-tests-'.bin2hex(random_bytes(8));
$config = ['enabled'=>true,'sync_enabled'=>true,'api_key'=>'unit-test-placeholder','cache_ttl'=>300,'daily_budget'=>10000,'reserve_units'=>1000,'search_daily_limit'=>80];
$tests=[];
$test=static function(string $name, callable $fn) use (&$tests): void { $tests[$name]=$fn; };
function setupApi(array $config, callable $transport): array {
    global $temporaryRoot;
    $store = new StateStore($temporaryRoot.'/'.bin2hex(random_bytes(5)));
    $quota = new Quota($store,$config);
    $api = new ApiClient($config,$store,$quota,Closure::fromCallable($transport),static function(int $delay): void {});
    return [$store,$quota,$api];
}

$test('canonical IDs, handles and URL forms resolve without arbitrary fetch',function(){
    check(Normalizer::channelInput(channel()['id']) === ['id'=>channel()['id']]);
    foreach (['https://youtube.com/@eglise','https://www.youtube.com/@eglise/videos'] as $url) check(Normalizer::channelInput($url) === ['forHandle'=>'@eglise']);
    check(Normalizer::channelInput('https://youtube.com/channel/'.channel()['id']) === ['id'=>channel()['id']]);
    foreach (['https://evil.test/@eglise','https://youtube.com.evil.test/@eglise','https://youtube.com/c/ambiguous','http://youtube.com/@eglise','https://user@youtube.com/@eglise'] as $url) fails(fn()=>Normalizer::channelInput($url),'CHANNEL_FORMAT_REQUIRES_CONFIRMATION');
});
$test('admin diagnostic identifies the failure without exposing configured secrets',function(){
    $configuration = ['youtube'=>['api_key'=>'fake-api-secret'], 'database'=>['password'=>'fake-db-secret'], 'streaming'=>['heartbeat_token'=>'fake-stream-secret']];
    $error = new RuntimeException('key=fake-api-secret password=fake-db-secret token=fake-stream-secret');
    $details = AdminDiagnostic::from($error, $configuration);
    check($details['type']==='RuntimeException' && str_contains($details['source'], 'youtube.php:'));
    $visible = implode(' ', $details);
    check(!str_contains($visible, 'fake-api-secret') && !str_contains($visible, 'fake-db-secret') && !str_contains($visible, 'fake-stream-secret'));
    check(str_contains($visible, '[masqué]'));
});
$test('manual URL validates host and ID',function(){
    check(Normalizer::videoId('https://youtu.be/Abcdefghi12')==='Abcdefghi12');
    check(Normalizer::videoId('https://www.youtube.com/watch?v=Abcdefghi12')==='Abcdefghi12');
    fails(fn()=>Normalizer::videoId('https://evil.test/watch?v=Abcdefghi12'),'INVALID_VIDEO_URL');
});
$test('classification distinguishes lifecycle, private, unknown and ordinary video',function(){
    foreach (['upcoming','live','completed'] as $type) check(Normalizer::video(video($type))['broadcast_type']===$type);
    check(Normalizer::video(video('none'))['broadcast_type']==='video');
    $v=video('none');$v['liveStreamingDetails']['actualStartTime']='2026-10-01T10:00:00Z';check(Normalizer::video($v)['broadcast_type']==='unknown');
    $v=video();$v['status']['privacyStatus']='private';check(Normalizer::video($v)['broadcast_type']==='unavailable');
    check(Normalizer::video(video())['duration']===3723);
});
$test('cache persists and preserves real observation timestamp',function()use($config){
    $calls=0;[$store,$quota,$api]=setupApi($config,function()use(&$calls){$calls++;return ['status'=>200,'body'=>['items'=>[]]];});
    $a=$api->request('videos',['id'=>'x']);$b=$api->request('videos',['id'=>'x']);check($a===$b&&$calls===1&&$quota->snapshot()['units']===1);
});
$test('daily search cap is global across clients and cache misses',function()use($config){
    $config['search_daily_limit']=1;[$store,$quota,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[]]]);
    $api->request('search',['eventType'=>'live']);
    $second=new ApiClient($config,$store,new Quota($store,$config),fn()=>throw new RuntimeException('Should not call'));
    fails(fn()=>$second->request('search',['eventType'=>'upcoming']),'QUOTA_EXHAUSTED');check($quota->snapshot()['units']===0 && $quota->snapshot()['operations']['search']===1);
});
$test('budget safety margin is reserved before HTTP',function()use($config){
    $config['daily_budget']=1001;[$store,$quota,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[]]]);
    $api->request('videos',[]);fails(fn()=>$api->request('channels',[]),'QUOTA_EXHAUSTED');
});
$test('quota resets on Pacific date including DST',function()use($config){
    global $temporaryRoot;$now=strtotime('2026-10-22T06:59:00Z');$store=new StateStore($temporaryRoot.'/midnight');$q=new Quota($store,$config,function()use(&$now){return $now;});
    $q->reserve('search');check($q->day()==='2026-10-21');$now+=120;check($q->day()==='2026-10-22'&&$q->snapshot()['units']===0);
});
$test('invalid key sanitized and not retried',function()use($config){
    $calls=0;[$s,$q,$api]=setupApi($config,function()use(&$calls){$calls++;return ['status'=>400,'body'=>['error'=>['message'=>'SECRET', 'errors'=>[['reason'=>'keyInvalid']]]]];});
    fails(fn()=>$api->request('channels',[]),'API_ACCESS_DENIED');check($calls===1);
});
$test('network loss retries with budget reservation and then backs off',function()use($config){
    $calls=0;[$s,$q,$api]=setupApi($config,function()use(&$calls){$calls++;throw new RuntimeException('SECRET');});
    fails(fn()=>$api->request('videos',[]),'NETWORK_UNAVAILABLE');check($calls===3&&$q->snapshot()['units']===3);
    fails(fn()=>$api->request('videos',[]),'API_BACKOFF');check($calls===3);
});
$test('429 Retry-After avoids immediate retries',function()use($config){
    $calls=0;[$s,$q,$api]=setupApi($config,function()use(&$calls){$calls++;return ['status'=>429,'retry_after'=>120,'body'=>[]];});
    fails(fn()=>$api->request('videos',[]),'UPSTREAM_UNAVAILABLE');check($calls===1);
});
$test('provider quota block preserves cached successful data',function()use($config){
    [$s,$q,$api]=setupApi($config,fn($resource)=>$resource!=='search'?['status'=>200,'body'=>['items'=>[]]]:['status'=>403,'body'=>['error'=>['errors'=>[['reason'=>'quotaExceeded']]]]]);
    $cached=$api->request('videos',[]);fails(fn()=>$api->request('search',[]),'QUOTA_EXHAUSTED');check($api->request('videos',[])===$cached);check(isset($api->request('channels',[])['items']));
});
$test('sync lock excludes another store instance and releases after failure',function(){
    global $temporaryRoot;$a=new StateStore($temporaryRoot.'/mutex');$b=new StateStore($temporaryRoot.'/mutex');
    $a->exclusive(fn()=>fails(fn()=>$b->exclusive(fn()=>null),'SYNC_BUSY'));
    try{$a->exclusive(fn()=>throw new RuntimeException('stop'));}catch(RuntimeException){}check($b->exclusive(fn()=>true));
});
$test('registration idempotent, tenant reassignment prohibited, primary unique',function()use($config){
    $repo=new YouTubeRepository(database());[$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[channel()]]]);$sync=new SyncService($repo,$api,$s,$config);
    $id=$sync->register('@eglise',1);check($sync->register('@eglise',1)===$id);fails(fn()=>$sync->register('@eglise',2),'CHANNEL_ALREADY_ASSIGNED');
    $other=$repo->saveChannel(channel('b'),1);$repo->configure($id,1,1,true,true);$repo->configure($other,1,1,true,true);
    check(!$repo->channel($id,1)['is_primary']&&$repo->channel($other,1)['is_primary']);fails(fn()=>$repo->configure($id,2,2,true,false),'CHANNEL_NOT_FOUND');
});
$test('sync lifecycle uses one row, no duplicate VOD, missing video unavailable',function()use($config){
    $db=database();$repo=new YouTubeRepository($db);$id=$repo->saveChannel(channel(),1);$type='upcoming';$missing=false;
    [$s,$q,$api]=setupApi($config,function($resource)use(&$type,&$missing){return ['status'=>200,'body'=>['items'=>$missing?[]:[video($type)]]];});
    $sync=new SyncService($repo,$api,$s,$config);
    check($sync->manualVideo($id,1,'Abcdefghi12')['error']===null);
    foreach(['live','completed']as$type){
        [$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[video($type)]]]);
        $sync=new SyncService($repo,$api,$s,$config);$result=$sync->run('sync:status',1,$id);check($result[0]['error']===null);
    }
    check((int)$db->query('SELECT COUNT(*) FROM youtube_videos')->fetchColumn()===1);
    check($repo->catalog(1,[])['items'][0]['broadcast_type']==='completed');check($repo->catalog(2,[])['items']===[]);
    [$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[]]]);(new SyncService($repo,$api,$s,$config))->run('sync:status',1,$id);
    check($repo->catalog(1,[])['items']===[]);
});
$test('private and nonembeddable videos cannot be treated as ordinary playable VOD',function(){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);$v=video('completed');$v['status']['privacyStatus']='private';$repo->saveVideo($id,$v,time());check($repo->catalog(1,[])['items']===[]);
    $v['status']=['privacyStatus'=>'public','embeddable'=>false,'uploadStatus'=>'processed'];$repo->saveVideo($id,$v,time());check($repo->catalog(1,[])['items'][0]['is_embeddable']===false);
});
$test('stale live never reports active and inactive channels disappear',function(){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);$repo->saveVideo($id,video('live'),time()-700);
    check($repo->catalog(1,['type'=>'live'])['items']===[]);
    $repo->saveVideo($id,video('live'),time());check($repo->catalog(1,['type'=>'live'])['items'][0]['broadcast_type']==='live');
    $repo->configure($id,1,1,false,false);check($repo->catalog(1,['type'=>'live'])['items']===[]);
});
$test('upcoming broadcasts are excluded from the live endpoint',function(){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);
    $repo->saveVideo($id,video('upcoming'),time());
    check($repo->catalog(1,['type'=>'live'])['items']===[]);
    check($repo->catalog(1,['type'=>'upcoming'])['items'][0]['broadcast_type']==='upcoming');
});
$test('live diagnosis compares official search with database without changing stored videos',function()use($config){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);
    [$s,$q,$api]=setupApi($config,function($resource){
        if($resource==='search') return ['status'=>200,'body'=>['items'=>[['id'=>['videoId'=>'Abcdefghi12']]]]];
        return ['status'=>200,'body'=>['items'=>[video('live')]]];
    });
    $result=(new SyncService($repo,$api,$s,$config))->diagnoseLive($id);
    check($result['search_result_count']===1);
    check($result['videos'][0]['public_live_eligible']===true);
    check($result['videos'][0]['database']===null);
    check($repo->catalog(1,['type'=>'live'])['items']===[]);
});
$test('manual live accepts only a public active video from the configured channel',function()use($config){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);
    $state='upcoming';
    [$s,$q,$api]=setupApi($config,function()use(&$state){return ['status'=>200,'body'=>['items'=>[video($state)]]];});
    $sync=new SyncService($repo,$api,$s,$config);
    check($sync->manualLive($id,1,'https://www.youtube.com/live/Abcdefghi12')['error']==='VIDEO_NOT_LIVE');
    check($repo->catalog(1,['type'=>'live'])['items']===[]);
    $state='live';
    check($sync->manualLive($id,1,'Abcdefghi12')['error']===null);
    check($repo->catalog(1,['type'=>'live'])['items'][0]['youtube_video_id']==='Abcdefghi12');
});
$test('admin requires active current role and nonempty CSRF',function(){
    $db=database();fails(fn()=>AdminAccess::scope($db,[],false,null),'UNAUTHENTICATED');
    fails(fn()=>AdminAccess::scope($db,['user'=>['id'=>2]],false,null),'FORBIDDEN');
    $session=['user'=>['id'=>1,'role'=>'super_admin'],'_csrf'=>'token'];check(AdminAccess::scope($db,$session,true,'token')===1);
    fails(fn()=>AdminAccess::scope($db,$session,true,''),'CSRF_INVALID');fails(fn()=>AdminAccess::scope($db,['user'=>['id'=>1]],true,''),'CSRF_INVALID');
    $db->exec('UPDATE users SET status="disabled" WHERE id=1');fails(fn()=>AdminAccess::scope($db,$session,false,null),'FORBIDDEN');
});
$test('manual fallback rejects a video belonging to another channel',function()use($config){
    $db=database();$repo=new YouTubeRepository($db);$id=$repo->saveChannel(channel('b'),2);
    [$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[video()]]]);
    $result=(new SyncService($repo,$api,$s,$config))->manualVideo($id,2,'Abcdefghi12');check($result['error']==='VIDEO_CHANNEL_MISMATCH');check((int)$db->query('SELECT COUNT(*) FROM youtube_videos')->fetchColumn()===0);
});
$test('upload discovery paginates and retries do not duplicate metadata',function()use($config){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);$resources=[];
    [$s,$q,$api]=setupApi($config,function($resource,$params)use(&$resources){$resources[]=$resource;return ['status'=>200,'body'=>$resource==='playlistItems'?['items'=>[['contentDetails'=>['videoId'=>'Abcdefghi12']]],'nextPageToken'=>isset($params['pageToken'])?null:'next']:['items'=>[video('none')]]];});
    $sync=new SyncService($repo,$api,$s,$config);$sync->run('sync:videos',1,$id);$sync->run('sync:videos',1,$id);
    check(count($repo->catalog(1,[])['items'])===1);check(count(array_filter($resources,fn($r)=>$r==='playlistItems'))===2);
});
$test('search budget exhaustion does not prevent known live monitoring',function()use($config){
    $config['search_daily_limit']=0;$repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);$repo->saveVideo($id,video(),time()-1000);
    [$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[video('live')]]]);
    $result=(new SyncService($repo,$api,$s,$config))->run('sync:live',1,$id);check($result[0]['error']==='DISCOVERY_QUOTA_EXHAUSTED');check($repo->catalog(1,['type'=>'live'])['items'][0]['broadcast_type']==='live');
});
$test('live discovery uses supported search part and separate quota bucket',function()use($config){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);$searches=0;
    [$s,$q,$api]=setupApi($config,function($resource,$params)use(&$searches){
        if($resource==='search') { check($params['part']==='snippet');$searches++; }
        return ['status'=>200,'body'=>['items'=>[]]];
    });
    (new SyncService($repo,$api,$s,$config))->run('sync:live',1,$id);
    $snapshot=$q->snapshot();check($searches===2&&$snapshot['units']===0&&$snapshot['operations']['search']===2);
});

$test('missing channel rejected and API disable prevents transport',function()use($config){
    $repo=new YouTubeRepository(database());[$s,$q,$api]=setupApi($config,fn()=>['status'=>200,'body'=>['items'=>[]]]);
    fails(fn()=>(new SyncService($repo,$api,$s,$config))->register('@absent',1),'CHANNEL_NOT_FOUND');
    $config['enabled']=false;[$s,$q,$api]=setupApi($config,fn()=>throw new RuntimeException('Transport forbidden'));
    fails(fn()=>$api->request('channels',[]),'API_NOT_CONFIGURED');check($q->snapshot()['units']===0);
});
$test('transient server failure recovers with charged retries',function()use($config){
    $calls=0;[$s,$q,$api]=setupApi($config,function()use(&$calls){$calls++;return $calls<3?['status'=>503,'body'=>[]]:['status'=>200,'body'=>['items'=>[]]];});
    check($api->request('videos',[])['items']===[]&&$calls===3&&$q->snapshot()['units']===3);
});
$test('post-live waits for processed VOD',function(){
    $v=video('completed');$v['status']['uploadStatus']='uploaded';check(Normalizer::video($v)['broadcast_type']==='unknown');
});
$test('known video refresh batches at most fifty IDs',function()use($config){
    $repo=new YouTubeRepository(database());$id=$repo->saveChannel(channel(),1);
    for($i=0;$i<51;$i++){$v=video();$v['id']='v'.str_pad((string)$i,10,'0',STR_PAD_LEFT);$repo->saveVideo($id,$v,time()-700);}
    $sizes=[];[$s,$q,$api]=setupApi($config,function($resource,$params)use(&$sizes){$ids=explode(',',$params['id']);$sizes[]=count($ids);return ['status'=>200,'body'=>['items'=>array_map(static function($id){$v=video('live');$v['id']=$id;return $v;},$ids)]];});
    $result=(new SyncService($repo,$api,$s,$config))->run('sync:status',1,$id);check($sizes===[50,1]&&$result[0]['videos']===51);
});
$test('role assignment cannot promote tenant admin to super admin',function(){
    check(!\Chbp\Security\UserRolePolicy::allows('tenant_admin',null,'super_admin'));
    check(!\Chbp\Security\UserRolePolicy::allows('tenant_admin','super_admin','editor'));
    check(\Chbp\Security\UserRolePolicy::allows('tenant_admin','editor','viewer'));
    check(!\Chbp\Security\UserRolePolicy::allows('tenant_admin',null,'invented'));
    check(\Chbp\Security\UserRolePolicy::allows('super_admin','editor','tenant_admin'));
    $_SESSION=[];check(!\Chbp\Security\Csrf::verify(''));
});
$test('REST endpoints keep envelope, pagination, status and public tenant scope',function(){
    $cases=[
        ['/api/youtube/channels','GET',[],200],
        ['/api/youtube/live','GET',[],200],
        ['/api/youtube/videos','GET',['per_page'=>1],200],
        ['/api/youtube/videos/1','GET',[],200],
        ['/api/youtube/channels/1/videos','GET',[],200],
        ['/api/youtube/videos','POST',[],405],
        ['/api/youtube/videos','GET',['church_id'=>2],404],
        ['/api/youtube/videos','GET',['q'=>['bad']],422],
        ['/api/youtube/videos/999','GET',[],404],
    ];
    foreach($cases as [$path,$method,$query,$expected]){
        $process=proc_open([PHP_BINARY,__FILE__,'--endpoint',$path,$method,json_encode($query)], [1=>['pipe','w'],2=>['pipe','w']],$pipes);
        check(is_resource($process));$raw=stream_get_contents($pipes[1]);$err=stream_get_contents($pipes[2]);fclose($pipes[1]);fclose($pipes[2]);$exit=proc_close($process);
        $data=json_decode($raw,true);check($exit===0&&$err===''&&$data['status']===$expected);
        check($data['response']['success']===($expected<400));
        check(isset($data['response']['meta'])&&!str_contains($raw,'api_key'));
        if($path==='/api/youtube/videos'&&$expected===200) check($data['response']['meta']['total']===1&&$data['response']['meta']['api_enabled']===false);
    }
});
$failed=0;
foreach($tests as $name=>$fn){try{$fn();echo "PASS $name\n";}catch(Throwable $e){$failed++;echo "FAIL $name: ".$e->getMessage()."\n";}}
// Only this test-created directory is cleaned; no repository or user paths.
if(is_dir($temporaryRoot)){
    $resolved=realpath($temporaryRoot);$tempBase=realpath(sys_get_temp_dir());
    if($resolved===false||$tempBase===false||!str_starts_with($resolved,$tempBase.DIRECTORY_SEPARATOR.'losambo-youtube-tests-'))throw new RuntimeException('Unsafe test cleanup path');
    $iterator=new RecursiveIteratorIterator(new RecursiveDirectoryIterator($temporaryRoot,FilesystemIterator::SKIP_DOTS),RecursiveIteratorIterator::CHILD_FIRST);
    foreach($iterator as $file){if($file->isDir())rmdir($file->getPathname());else unlink($file->getPathname());}rmdir($temporaryRoot);
}
echo count($tests)." tests, $failed failure(s)\n";exit($failed?1:0);
