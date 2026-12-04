<?php
declare(strict_types=1);
use Chbp\Middleware\Permission;
use Chbp\Controllers\Admin\CrudController;
use Chbp\Controllers\Admin\ReplayController;
use Chbp\Controllers\Admin\ProgramController;
use Chbp\Controllers\Admin\LiveCaptionController;
use Chbp\Repositories\AdminRepository;
use Chbp\Repositories\ContentRepository;
use Chbp\Security\Csrf;
use Chbp\Services\AuthService;
use Chbp\Services\AuditService;
use Chbp\Services\Database;
use Chbp\Services\ChannelStreamingService;
use Chbp\Services\StreamCheckService;
use Chbp\Services\UploadService;
use Chbp\Services\LiveCaptionService;
use Chbp\Services\LiveViewerService;
use Chbp\Services\MediaViewService;
use Chbp\Services\ShareLinkService;
use Chbp\Support\Response;
use Chbp\Support\ApiLanguage;
use Chbp\Support\RateLimiter;
use Chbp\Controllers\ClientFeaturesController;
use Chbp\Controllers\MemberMediaController;
use Chbp\Controllers\ThoughtsController;
use Chbp\Controllers\Admin\VodPlaylistController;
use Chbp\Repositories\VodPlaylistRepository;
use Chbp\Controllers\Admin\AppReleaseController;
use Chbp\Controllers\AppReleasePublicController;
use Chbp\Repositories\AppReleaseRepository;

if(PHP_SAPI!=='cli'){
    ini_set('display_errors','0');
    ini_set('display_startup_errors','0');
    ini_set('log_errors','1');
    error_reporting(E_ALL);
}
$requestId=bin2hex(random_bytes(8));
header('X-Request-ID: '.$requestId);
require_once dirname(__DIR__).'/bootstrap/autoload.php';
$config=['environment'=>'production','debug'=>false];
set_exception_handler(static function(Throwable $e)use(&$config,$requestId):void{
    $path=(string)(parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH)?:'/');
    error_log('request_id='.$requestId.' route='.$path.' '.(string)$e);
    $debug=$config['environment']!=='production'&&$config['debug'];
    if($e instanceof RuntimeException&&$e->getMessage()==='CSRF_INVALID'){
        if(str_starts_with($path,'/api/'))Response::error('CSRF_INVALID','La session du formulaire a expiré.',403);
        Response::view('errors/403',[],403);
    }
    if(str_starts_with($path,'/api/'))Response::error('INTERNAL_ERROR',$debug?$e->getMessage():'Une erreur interne est survenue.',500);
    Response::view('errors/500',['debug'=>$debug?$e->getMessage():null],500);
});
set_error_handler(static function(int $severity,string $message,string $file,int $line):bool{
    if(!(error_reporting()&$severity))return false;
    if($severity&E_WARNING||$severity&E_NOTICE||$severity&E_USER_WARNING||$severity&E_USER_NOTICE)throw new ErrorException($message,0,$severity,$file,$line);
    return false;
});
$config=require dirname(__DIR__).'/bootstrap/app.php';
$origin=$_SERVER['HTTP_ORIGIN']??'';if($origin&&in_array($origin,$config['cors_origins'],true)){header('Access-Control-Allow-Origin: '.$origin);header('Vary: Origin');}header('X-Content-Type-Options: nosniff');header('X-Frame-Options: SAMEORIGIN');header('Referrer-Policy: strict-origin-when-cross-origin');
$path=rtrim(parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH),'/')?:'/';$method=$_SERVER['REQUEST_METHOD']??'GET';
try{$db=Database::connect($config);}
catch(PDOException $e){
    if($path==='/api/v1/health'){$driverCode=(int)($e->errorInfo[1]??0);[$code,$message]=match($driverCode){1045=>['DATABASE_AUTH_FAILED','MySQL refuse le nom d’utilisateur ou le mot de passe.'],1044=>['DATABASE_PERMISSION_DENIED','L’utilisateur MySQL n’a pas accès à cette base.'],1049=>['DATABASE_NOT_FOUND','La base de données configurée est introuvable.'],2002=>['DATABASE_UNREACHABLE','Le serveur MySQL est inaccessible avec cet hôte ou ce port.'],default=>['DATABASE_UNAVAILABLE','La connexion à la base de données a échoué.']};Response::error($code,$message,503);}
    throw $e;
}catch(RuntimeException $e){if($e->getMessage()==='DATABASE_NOT_CONFIGURED'&&$path==='/api/v1/health')Response::error('DATABASE_NOT_CONFIGURED','La base SmartDTM doit être configurée.',503);throw $e;}
$fixedTenant=(int)($config['church_tenant_id']??0);
$tenant=$fixedTenant>0?$fixedTenant:max(1,(int)($_SESSION['user']['tenant_id']??1));
if($fixedTenant>0&&str_starts_with($path,'/admin')&&isset($_SESSION['user']['tenant_id'])&&(int)$_SESSION['user']['tenant_id']!==$fixedTenant)Response::view('errors/403',[],403);
if($fixedTenant<1&&((str_starts_with($path,'/api/v1')&&$path!=='/api/v1/health')||str_starts_with($path,'/api/youtube')))Response::error('CHURCH_NOT_CONFIGURED','Le contexte SmartDTM doit être configuré.',503);
if($fixedTenant<1&&($path==='/telecharger'||str_starts_with($path,'/download/')))Response::view('errors/500',[],503);
if($path==='/api/v1/media/views'&&$method==='POST'){
    header('Cache-Control: no-store, private');
    if((int)($_SERVER['CONTENT_LENGTH']??0)>512)Response::error('VALIDATION_ERROR','Événement de lecture invalide.',422);
    if(!RateLimiter::allow('media-view:'.$tenant.':'.($_SERVER['REMOTE_ADDR']??'unknown'),600,3600,dirname(__DIR__).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Trop de lectures enregistrées.',429);
    $payload=json_decode(file_get_contents('php://input',false,null,0,513)?:'',true);
    if(!is_array($payload))Response::error('VALIDATION_ERROR','Événement de lecture invalide.',422);
    try{$count=(new MediaViewService($db))->record($tenant,(string)($payload['kind']??''),(int)($payload['id']??0),(string)($payload['event_id']??''));Response::json(['view_count'=>$count]);}
    catch(InvalidArgumentException){Response::error('VALIDATION_ERROR','Événement de lecture invalide.',422);}
    catch(OutOfBoundsException){Response::error('RESOURCE_NOT_FOUND','Vidéo indisponible.',404);}
}
if(preg_match('#^/api/v1/member/(register|login|logout|me|profile|password)$#D',$path,$m))(new MemberMediaController($db,$config))->account($m[1],$method,$tenant);
if($path==='/api/v1/thoughts'||preg_match('#^/api/v1/member/(thoughts(?:/image|/[1-9][0-9]*)?|profile/photo)$#D',$path))(new ThoughtsController($db,$config))->handle($path,$method,$tenant);
if(preg_match('#^/api/v1/media/replays/(\d+)/guest-access$#D',$path,$m))(new MemberMediaController($db,$config))->guestAccess($tenant,(int)$m[1],$method);
if(preg_match('#^/api/v1/media/replays/(\d+)/(stream|download)$#D',$path,$m)&&in_array($method,['GET','HEAD'],true))(new MemberMediaController($db,$config))->media($tenant,(int)$m[1],$m[2]==='download');
if(preg_match('#^/admin/media/replays/(\d+)$#D',$path,$m)&&in_array($method,['GET','HEAD'],true))(new MemberMediaController($db,$config))->media($tenant,(int)$m[1],false,true);
if($method==='GET'&&preg_match('#^/api/v1/share/([A-Za-z0-9_-]{48})$#D',$path,$m)){
    if(!is_string($config['vod']['share_key'])||!preg_match('/^[a-f0-9]{64}$/iD',$config['vod']['share_key']))Response::error('RESOURCE_NOT_FOUND','Vidéo introuvable.',404);
    header('Cache-Control: public, max-age=60');
    try{$sharedId=(new ShareLinkService((string)$config['vod']['share_key']))->decode($tenant,$m[1]);}catch(InvalidArgumentException){$sharedId=null;}
    $shared=$sharedId!==null?(new ContentRepository($db,$config['languages'],$config['default_language']))->replay($tenant,$sharedId):null;
    if(!$shared)Response::error('RESOURCE_NOT_FOUND','Vidéo introuvable.',404);
    Response::json(['id'=>(int)$shared['id'],'title'=>$shared['title'],'thumbnail_url'=>$shared['thumbnail_url']??null]);
}
if (preg_match('#^/api/v1/(announcements|playlists(?:/\d+/videos)?|church-contact|donation-methods|prayer-requests)$#D', $path)) (new ClientFeaturesController($db,$config))->public($path,$method,$tenant);
if (str_starts_with($path,'/admin/client/')) (new ClientFeaturesController($db,$config))->admin($path,$method);
if($method==='GET'&&$path==='/api/v1/vod-playlists')Response::json((new VodPlaylistRepository($db))->publicList($tenant));
if($method==='GET'&&preg_match('#^/api/v1/vod-playlists/(\d+)/videos$#D',$path,$m))Response::json((new VodPlaylistRepository($db))->publicVideos($tenant,(int)$m[1]));
if($path==='/admin/vod-playlists'){$controller=new VodPlaylistController($db);if($method==='GET')$controller->index();if($method==='POST')$controller->save();Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);}
if($method==='GET'&&preg_match('#^/admin/vod-playlists/(\d+)$#D',$path,$m))(new VodPlaylistController($db))->show((int)$m[1]);
if($method==='POST'&&preg_match('#^/admin/vod-playlists/(\d+)/videos$#D',$path,$m))(new VodPlaylistController($db))->addVideo((int)$m[1]);
if($method==='POST'&&preg_match('#^/admin/vod-playlists/(\d+)/videos/(\d+)/remove$#D',$path,$m))(new VodPlaylistController($db))->removeVideo((int)$m[1],(int)$m[2]);
if($method==='POST'&&preg_match('#^/admin/vod-playlists/(\d+)/videos/(\d+)/move$#D',$path,$m))(new VodPlaylistController($db))->moveVideo((int)$m[1],(int)$m[2]);
// Isolated YouTube routes: sanitized failures, no API keys or upstream diagnostics.
if (str_starts_with($path, '/api/youtube') || $path === '/admin/youtube') {
    $youtubeAdminAuthorized = false;
    try {
        if ($path === '/admin/youtube') {
            \Chbp\Services\YouTube\AdminAccess::scope($db, $_SESSION, $method === 'POST', is_string($_POST['_csrf'] ?? null) ? $_POST['_csrf'] : null);
            $youtubeAdminAuthorized = true;
        }
        if (!isset($config['youtube']) || !is_array($config['youtube'])) {
            throw new \Chbp\Services\YouTube\YouTubeException('YOUTUBE_CONFIG_MISSING');
        }
        if ($path === '/admin/youtube') {
            $module = new \Chbp\Services\YouTube\Module($db, $config['youtube']);
            header('Cache-Control: no-store, private');
            (new \Chbp\Controllers\Admin\YouTubeController($db, $module, $config['youtube']))->handle($method);
        }
        (new \Chbp\Controllers\YouTubeApiController(new \Chbp\Repositories\YouTubeRepository($db), $config['youtube']))->handle($path, $method, $_GET);
    } catch (Throwable $e) {
        $schemaMissing = $e instanceof PDOException && (($e->errorInfo[1] ?? null) == 1146 || $e->getCode() === '42S02');
        $code = $schemaMissing ? 'YOUTUBE_SCHEMA_MISSING' : ($e instanceof \Chbp\Services\YouTube\YouTubeException ? $e->reason : 'YOUTUBE_UNAVAILABLE');
        $status = $e instanceof \Chbp\Services\YouTube\YouTubeException ? $e->httpStatus : 503;
        // Log only safe metadata; exception messages may contain secrets or SQL.
        $diagnostic = 'youtube code='.$code.' type='.get_debug_type($e);
        if ($e instanceof PDOException) {
            $diagnostic .= ' sqlstate='.preg_replace('/[^A-Z0-9]/', '', (string)$e->getCode());
            $diagnostic .= ' db_code='.(int)($e->errorInfo[1] ?? 0);
        }
        error_log($diagnostic.' at='.basename($e->getFile()).':'.$e->getLine());
        header('Cache-Control: no-store');
        if ($path === '/admin/youtube') {
            if ($status === 401) { header('Location: /admin/login'); exit; }
            $adminDiagnostic = $youtubeAdminAuthorized
                ? \Chbp\Services\YouTube\AdminDiagnostic::from($e, $config)
                : null;
            \Chbp\Support\Response::view('admin/youtube/error', ['code'=>$code, 'adminDiagnostic'=>$adminDiagnostic], $status);
        }
        \Chbp\Support\Response::error($code, 'Le service YouTube est temporairement indisponible ou la demande est invalide.', $status);
    }
}
if($path==='/api/v1/broadcaster/heartbeat'&&$method==='POST'){header('Cache-Control: no-store');if(!RateLimiter::allow('heartbeat:'.($_SERVER['REMOTE_ADDR']??'unknown'),30,60,dirname(__DIR__).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Trop de requêtes de heartbeat.',429);$payload=json_decode(file_get_contents('php://input')?:'{}',true);$token=preg_replace('/^Bearer\s+/i','',$_SERVER['HTTP_AUTHORIZATION']??'');try{Response::json((new ChannelStreamingService($db,$config['streaming']))->heartbeat($token,is_array($payload)?$payload:[]));}catch(DomainException){Response::error('UNAUTHORIZED','Token de heartbeat invalide.',401);}catch(InvalidArgumentException){Response::error('VALIDATION_ERROR','Heartbeat invalide.',422);}catch(OutOfBoundsException){Response::error('RESOURCE_NOT_FOUND','Chaîne introuvable.',404);}}
if($method==='GET'&&preg_match('#^/api/v1/channels/([a-z0-9-]+)/captions$#',$path,$m)){header('Cache-Control: no-store');Response::json((new LiveCaptionService($db))->languages($tenant,$m[1]));}
if($method==='GET'&&preg_match('#^/api/v1/channels/([a-z0-9-]+)/captions/(fr|en|ru)$#',$path,$m)){header('Cache-Control: no-store');Response::json((new LiveCaptionService($db))->activeCue($tenant,$m[1],$m[2]));}
if($method==='GET'&&preg_match('#^/api/v1/channels/([a-z0-9-]+)/live-viewers$#',$path,$m)){header('Cache-Control: public, max-age=5');try{Response::json((new LiveViewerService($db))->channelCount($tenant,$m[1]));}catch(OutOfBoundsException){Response::error('RESOURCE_NOT_FOUND','Chaîne introuvable.',404);}}
if($path==='/api/v1/live-viewers/join'&&$method==='POST'){header('Cache-Control: no-store');if(!RateLimiter::allow('viewer-join:'.($_SERVER['REMOTE_ADDR']??'unknown'),20,60,dirname(__DIR__).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Trop de tentatives.',429);$payload=json_decode(file_get_contents('php://input')?:'{}',true);try{Response::json((new LiveViewerService($db))->join($tenant,is_array($payload)?$payload:[]),201);}catch(InvalidArgumentException){Response::error('VALIDATION_ERROR','Session spectateur invalide.',422);}catch(OutOfBoundsException){Response::error('RESOURCE_NOT_FOUND','Chaîne introuvable.',404);}}
if($path==='/api/v1/live-viewers/heartbeat'&&$method==='POST'){header('Cache-Control: no-store');if(!RateLimiter::allow('viewer-heartbeat:'.($_SERVER['REMOTE_ADDR']??'unknown'),120,60,dirname(__DIR__).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Trop de requêtes.',429);$payload=json_decode(file_get_contents('php://input')?:'{}',true);try{Response::json((new LiveViewerService($db))->heartbeat($tenant,is_array($payload)?$payload:[]));}catch(InvalidArgumentException){Response::error('VALIDATION_ERROR','Heartbeat spectateur invalide.',422);}catch(DomainException){Response::error('VIEWER_SESSION_EXPIRED','Session spectateur expirée.',401);}}
if($path==='/api/v1/live-viewers/leave'&&$method==='POST'){header('Cache-Control: no-store');$payload=json_decode(file_get_contents('php://input')?:'{}',true);$token=(string)($payload['viewer_session_token']??'');if(strlen($token)!==64)Response::error('VALIDATION_ERROR','Token invalide.',422);(new LiveViewerService($db))->leave($tenant,$token);Response::json(['left'=>true]);}
if($method==='GET'&&preg_match('#^/api/v1/channels/([a-z0-9-]+)$#',$path,$m)){header('Cache-Control: public, max-age=30');$channel=(new ChannelStreamingService($db,$config['streaming']))->publicFind($tenant,$m[1]);$channel?Response::json($channel):Response::error('RESOURCE_NOT_FOUND','Chaîne introuvable.',404);}
if($method==='GET'&&preg_match('#^/api/v1/channels/([a-z0-9-]+)/(programs|schedule|replays)$#',$path,$m)){header('Cache-Control: public, max-age=30');$service=new ChannelStreamingService($db,$config['streaming']);if(!$service->publicFind($tenant,$m[1]))Response::error('RESOURCE_NOT_FOUND','Chaîne introuvable.',404);$data=$m[2]==='replays'?$service->channelReplays($tenant,$m[1]):$service->channelPrograms($tenant,$m[1],$m[2]==='schedule');Response::json($data,200,['count'=>count($data)]);}
if($path==='/api/v1/programs/current'&&$method==='GET'){$data=(new ChannelStreamingService($db,$config['streaming']))->currentPrograms($tenant);Response::json($data,200,['count'=>count($data)]);}
if($path==='/api/v1/programs/upcoming'&&$method==='GET'){$data=(new ChannelStreamingService($db,$config['streaming']))->upcomingPrograms($tenant);Response::json($data,200,['count'=>count($data)]);}
if($method==='GET'&&preg_match('#^/api/v1/replays/(\d+)$#',$path,$m)){$item=(new ContentRepository($db))->replay($tenant,(int)$m[1]);$item?Response::json($item):Response::error('RESOURCE_NOT_FOUND','Rediffusion introuvable.',404);}
if($path==='/api/v1/channels'&&$method==='GET'){
    foreach(['country','source_type','category','featured'] as $key)if(isset($_GET[$key])&&!is_string($_GET[$key]))Response::error('VALIDATION_ERROR','Filtre invalide.',422);
    if(!ApiLanguage::validFilter($_GET,$config['languages']))Response::error('VALIDATION_ERROR','Langue invalide.',422);
    header('Cache-Control: public, max-age=30');
    $channels=(new ChannelStreamingService($db,$config['streaming']))->publicList($tenant,$_GET);
    Response::json($channels,200,['count'=>count($channels),'generated_at'=>date(DATE_ATOM)]);
}
if($path==='/api/v1/health')Response::json(['status'=>'ok','api'=>true,'database'=>true]);
if($path==='/api/v1/app-releases/latest'&&$method==='GET')(new AppReleasePublicController($db,$config))->latest($tenant);
if(str_starts_with($path,'/api/v1')){header('Cache-Control: public, max-age=60, must-revalidate');$repo=new ContentRepository($db,$config['languages'],$config['default_language']);$route=substr($path,7)?:'/';$lang=ApiLanguage::resolve($_GET,$config['languages'],$config['default_language']);if($route==='/config')Response::json(['platform_name'=>$config['name'],'default_language'=>$config['default_language'],'languages'=>$config['languages'],'features'=>['live'=>true,'replays'=>true,'news'=>true]]);if($route==='/channels')Response::json($repo->channels($tenant));if($route==='/programs')Response::json($repo->programs($tenant,$_GET),200,['page'=>max(1,(int)($_GET['page']??1)),'per_page'=>min(100,max(1,(int)($_GET['per_page']??20)))]);if($route==='/replays')Response::json($repo->replays($tenant,$_GET));if($route==='/categories')Response::json($repo->categories($tenant,$lang));if($route==='/news')Response::json($repo->news($tenant,$_GET));if($route==='/search'){if(mb_strlen(trim($_GET['q']??''))<2)Response::error('VALIDATION_ERROR','La recherche doit contenir au moins 2 caractères.',422);Response::json($repo->search($tenant,trim($_GET['q']),$lang));}if(preg_match('#^/channels/(\d+)/live$#',$route,$m)){($live=$repo->live($tenant,(int)$m[1]))?Response::json($live):Response::error('RESOURCE_NOT_FOUND','La ressource demandée est introuvable.',404);}if(preg_match('#^/(channels|programs|replays|news)/(\d+)$#',$route,$m)){($item=$repo->find($m[1],$tenant,(int)$m[2]))?Response::json($item):Response::error('RESOURCE_NOT_FOUND','La ressource demandée est introuvable.',404);}if($route==='/home'){$channels=$repo->channels($tenant);$channel=$channels[0]??null;$live=$channel?$repo->live($tenant,(int)$channel['id']):null;Response::json(['tenant'=>['id'=>$tenant],'channel'=>$channel,'live'=>$live,'current_program'=>$live['current_program']??null,'next_program'=>$live['next_program']??null,'continue_watching'=>null,'recent_replays'=>$repo->replays($tenant,['per_page'=>6,'language'=>$lang]),'featured_replays'=>[],'popular_replays'=>[],'today_programs'=>$repo->programs($tenant,['date'=>date('Y-m-d'),'language'=>$lang]),'categories'=>$repo->categories($tenant,$lang),'featured_news'=>$repo->news($tenant,['per_page'=>5,'language'=>$lang])]);}Response::error('ENDPOINT_NOT_FOUND','Endpoint introuvable.',404);}
header('Cache-Control: no-store, private');
if($path==='/telecharger'&&$method==='GET')(new AppReleasePublicController($db,$config))->page($tenant);
if(in_array($method,['GET','HEAD'],true)&&preg_match('#^/download/(android|windows)/(latest|[1-9][0-9]*)$#D',$path,$m))(new AppReleasePublicController($db,$config))->download($tenant,$m[1],$m[2]==='latest'?null:(int)$m[2],$method==='HEAD');
if($path==='/'&&$method==='GET'){
    $churchId=(int)($config['church_tenant_id']??0);
    $home=['configured'=>$churchId>0,'church'=>[],'contact'=>[],'announcements'=>[],'thoughts'=>[],'programs'=>[],'live'=>[],'upcoming_live'=>[],'replays'=>[],'playlists'=>[],'app_releases'=>['android'=>null,'windows'=>null],'errors'=>[]];
    if($churchId>0){
        try{$s=$db->prepare('SELECT id,name FROM tenants WHERE id=:id LIMIT 1');$s->execute(['id'=>$churchId]);$home['church']=$s->fetch()?:[];}catch(Throwable $e){error_log('request_id='.$requestId.' home church '.get_debug_type($e));}
        try{$home['contact']=(new \Chbp\Repositories\ClientFeaturesRepository($db))->contact($churchId);}catch(Throwable $e){error_log('request_id='.$requestId.' home contact '.get_debug_type($e));}
        try{$home['announcements']=(new \Chbp\Repositories\ClientFeaturesRepository($db))->announcements($churchId);}catch(Throwable $e){error_log('request_id='.$requestId.' home announcements '.get_debug_type($e));}
        try{$home['thoughts']=(new \Chbp\Services\ThoughtsService($db))->active($churchId);}catch(Throwable $e){error_log('request_id='.$requestId.' home thoughts '.get_debug_type($e));}
        try{$home['programs']=(new ContentRepository($db,$config['languages'],$config['default_language']))->programs($churchId,['per_page'=>6,'upcoming'=>1]);}catch(Throwable $e){error_log('request_id='.$requestId.' home programs '.get_debug_type($e));$home['errors'][]='programmes';}
        try{$youtube=new \Chbp\Repositories\YouTubeRepository($db);$home['live']=$youtube->catalog($churchId,['type'=>'live','per_page'=>3])['items'];$home['upcoming_live']=$youtube->catalog($churchId,['type'=>'upcoming','per_page'=>6])['items'];}catch(Throwable $e){error_log('request_id='.$requestId.' home youtube '.get_debug_type($e));$home['errors'][]='directs';}
        try{$home['replays']=(new ContentRepository($db,$config['languages'],$config['default_language']))->replays($churchId,['per_page'=>6]);}catch(Throwable $e){error_log('request_id='.$requestId.' home replays '.get_debug_type($e));$home['errors'][]='vidéos';}
        try{$home['playlists']=(new VodPlaylistRepository($db))->publicList($churchId);}catch(Throwable $e){error_log('request_id='.$requestId.' home playlists '.get_debug_type($e));}
        try{$releaseRepo=new AppReleaseRepository($db);$releaseStorage=new \Chbp\Services\AppReleaseStorage($config['app_releases']['private_root'],$config['app_releases']['staging_root'],$config['app_releases']['public_root']);foreach(['android','windows'] as $platform){$release=$releaseRepo->latest($churchId,$platform);$home['app_releases'][$platform]=$release&&$releaseStorage->available($release)?$release:null;}}catch(Throwable $e){error_log('request_id='.$requestId.' home app releases '.get_debug_type($e));}
    }
    Response::view('public/home',compact('home'));
}
if($method==='GET'&&preg_match('#^/programs/(\d+)$#',$path,$m)){
    $program=(new ContentRepository($db,$config['languages'],$config['default_language']))->find('programs',$tenant,(int)$m[1]);
    if(!$program)Response::view('errors/404',[],404);
    $live=null;
    if(!empty($program['youtube_video_id']))try{foreach((new \Chbp\Repositories\YouTubeRepository($db))->catalog($tenant,['type'=>'live','per_page'=>50])['items'] as $candidate){if(($candidate['youtube_video_id']??'')===$program['youtube_video_id']&&empty($candidate['stale'])){$live=$candidate;break;}}}catch(Throwable $e){error_log('request_id='.$requestId.' program live '.get_debug_type($e));}
    Response::view('public/program',compact('program','live'));
}
if($method==='GET'&&preg_match('#^/videos/(\d+)$#',$path,$m)){
    $video=(new ContentRepository($db,$config['languages'],$config['default_language']))->replay($tenant,(int)$m[1]);
    if(!$video)Response::view('errors/404',[],404);
    if($config['vod']['secure_media']){$shareCode=basename((string)($video['share_url']??''));Response::view('public/share_video',compact('video','shareCode'));}
    Response::view('public/video',compact('video'));
}
if($method==='GET'&&preg_match('#^/v/([A-Za-z0-9_-]{48})$#D',$path,$m)){
    if(!is_string($config['vod']['share_key'])||!preg_match('/^[a-f0-9]{64}$/iD',$config['vod']['share_key']))Response::view('errors/404',[],404);
    try{$id=(new ShareLinkService((string)$config['vod']['share_key']))->decode($tenant,$m[1]);}catch(InvalidArgumentException){$id=null;}
    $video=$id!==null?(new ContentRepository($db,$config['languages'],$config['default_language']))->replay($tenant,$id):null;
    if(!$video)Response::view('errors/404',[],404);
    $shareCode=$m[1];
    if($config['vod']['secure_media']){ $sharePage=true; Response::view('public/share_video',compact('video','shareCode','sharePage')); }
    Response::view('public/video',compact('video'));
}
if($method==='GET'&&preg_match('#^/playlists/(\d+)$#D',$path,$m)){
    $playlistRepo=new VodPlaylistRepository($db);
    $playlist=$playlistRepo->publicFind($tenant,(int)$m[1]);
    if(!$playlist)Response::view('errors/404',[],404);
    $videos=$playlistRepo->publicVideos($tenant,(int)$m[1]);
    if($config['vod']['secure_media'])Response::view('public/secure_playlist',compact('playlist','videos'));
    Response::view('public/playlist',compact('playlist','videos'));
}
if($method==='GET'&&preg_match('#^/channels/([a-z0-9-]+)$#',$path,$m)){$service=new ChannelStreamingService($db,$config['streaming']);$channel=$service->publicFind($tenant,$m[1]);if(!$channel)Response::view('errors/404',[],404);$programs=$service->channelPrograms($tenant,$m[1],true);$replays=$config['vod']['secure_media']?[]:$service->channelReplays($tenant,$m[1]);Response::view('public/channels/show',compact('channel','programs','replays'));}
if($path==='/my-dtm'&&$method==='GET'){header('Cache-Control: no-store, private');Response::view('public/my_dtm',['configured'=>$fixedTenant>0]);}
if(!str_starts_with($path,'/admin'))Response::view('errors/404',[],404);
if($path==='/admin/login'&&$method==='GET')Response::view('auth/login',['csrf'=>Csrf::token()]);
if($path==='/admin/login'&&$method==='POST'){Csrf::enforce();$auth=new AuthService($db);if($auth->attempt($_POST['email']??'',$_POST['password']??'',$_SERVER['REMOTE_ADDR']??'')){header('Location: /admin');exit;}Response::view('auth/login',['csrf'=>Csrf::token(),'error'=>'Identifiants invalides ou compte temporairement verrouillé.'],422);}
if($path==='/admin/logout'&&$method==='POST'){Csrf::enforce();(new AuthService($db))->logout($_SERVER['REMOTE_ADDR']??'');header('Location: /admin/login');exit;}
Permission::enforce('dashboard.view');
if(str_starts_with($path,'/admin/app-releases')){
    $releaseAdmin=new AppReleaseController($db,$config,new AuditService($db));
    if($path==='/admin/app-releases'&&$method==='GET')$releaseAdmin->index();
    if($path==='/admin/app-releases/upload'&&$method==='POST')$releaseAdmin->import();
    if($path==='/admin/app-releases/upload-chunk'&&$method==='POST')$releaseAdmin->chunk();
    if($path==='/admin/app-releases/import-staged'&&$method==='POST')$releaseAdmin->import(true);
    if($method==='POST'&&preg_match('#^/admin/app-releases/([1-9][0-9]*)/(publish|archive|rollback)$#D',$path,$m))$releaseAdmin->action((int)$m[1],$m[2]);
}
$crud=new CrudController($db,new AdminRepository($db),new AuditService($db));
$programAdmin=new ProgramController($db,new AuditService($db));
$replayAdmin=new ReplayController($db,new AuditService($db),new UploadService(),$config);
$captionAdmin=new LiveCaptionController($db,new LiveCaptionService($db),new AuditService($db));
$adminRepo=new AdminRepository($db);
if($path==='/admin/audit'&&$method==='GET'){Permission::enforce('audit.view');Response::view('admin/audit/index',['activities'=>$adminRepo->auditLog(Permission::tenantId(),100,$_GET)]);}
if(preg_match('#^/admin/audit/(\d+)$#',$path,$m)&&$method==='GET'){Permission::enforce('audit.view');$entry=$adminRepo->auditEntry(Permission::tenantId(),(int)$m[1]);$entry?Response::view('admin/audit/show',compact('entry')):Response::view('errors/404',[],404);}
if($path==='/admin/settings'&&$method==='GET'){Permission::enforce('settings.manage');Response::view('admin/settings/index',['settings'=>$adminRepo->tenantSettings(Permission::tenantId()),'appConfig'=>$config]);}
if($path==='/admin/live-captions'&&$method==='GET')$captionAdmin->index();
if($path==='/admin/live-captions'&&$method==='POST')$captionAdmin->action();
if($path==='/admin/replays/create'&&$method==='GET')$replayAdmin->create();
if($path==='/admin/programs/create'&&$method==='GET')$programAdmin->form();
if($path==='/admin/programs'&&$method==='POST')$programAdmin->save();
if(preg_match('#^/admin/programs/(\d+)/edit$#',$path,$m)&&$method==='GET')$programAdmin->form((int)$m[1]);
if(preg_match('#^/admin/programs/(\d+)$#',$path,$m)&&$method==='POST')$programAdmin->save((int)$m[1]);
if($path==='/admin/replays'&&$method==='POST')$replayAdmin->store();
if(preg_match('#^/admin/replays/(\d+)/edit$#',$path,$m)&&$method==='GET')$replayAdmin->edit((int)$m[1]);
if(preg_match('#^/admin/replays/(\d+)$#',$path,$m)&&$method==='POST')$replayAdmin->update((int)$m[1]);
if(preg_match('#^/admin/replays/(\d+)/preview$#',$path,$m)&&$method==='GET')$replayAdmin->preview((int)$m[1]);
if(preg_match('#^/admin/replays/(\d+)/download-permission$#',$path,$m)&&$method==='POST')$replayAdmin->setDownloadPermission((int)$m[1]);
if(preg_match('#^/admin/replays/(\d+)/retry$#',$path,$m)&&$method==='POST')$replayAdmin->retry((int)$m[1]);
if(preg_match('#^/admin/replays/(\d+)/finalize-direct$#',$path,$m)&&$method==='POST')$replayAdmin->finalizeDirect((int)$m[1]);
if(preg_match('#^/admin/channels/(\d+)/preview$#',$path,$m)&&$method==='GET'){Permission::enforce('channels.manage');$channel=$adminRepo->find('channels',Permission::tenantId(),(int)$m[1]);if(!$channel)Response::view('errors/404',[],404);$diagnostic=(new StreamCheckService($config['streaming']['allowed_hosts']??[]))->check((string)$channel['stream_url']);$adminRepo->recordStreamCheck(Permission::tenantId(),(int)$m[1],$diagnostic);$channel=$adminRepo->find('channels',Permission::tenantId(),(int)$m[1]);Response::view('admin/channels/preview',compact('channel','diagnostic'));}
if(preg_match('#^/admin/(channels|programs|replays|news|categories|users)$#',$path,$m)){if($method==='GET')$crud->index($m[1]);if($method==='POST')$crud->store($m[1]);}
if(preg_match('#^/admin/(channels|programs|replays|news|categories|users)/create$#',$path,$m)&&$method==='GET')$crud->create($m[1]);
if(preg_match('#^/admin/(channels|programs|replays|news|categories|users)/(\d+)$#',$path,$m)){if($method==='GET')$crud->show($m[1],(int)$m[2]);if($method==='POST')$crud->update($m[1],(int)$m[2]);}
if(preg_match('#^/admin/(channels|programs|replays|news|categories|users)/(\d+)/edit$#',$path,$m)&&$method==='GET')$crud->edit($m[1],(int)$m[2]);
if(preg_match('#^/admin/(channels|programs|replays|news|categories|users)/(\d+)/(archive|restore)$#',$path,$m)&&$method==='POST')$crud->archive($m[1],(int)$m[2],$m[3]==='restore');
if($path==='/admin'){$tid=Permission::tenantId();$stats=(new AdminRepository($db))->dashboard($tid);Response::view('admin/dashboard',['stats'=>$stats]);}
Response::view('errors/404',[],404);
