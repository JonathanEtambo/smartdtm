<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Middleware\Permission;
use Chbp\Security\Csrf;
use Chbp\Validation\Validator;
use Chbp\Validation\AdminValidators;
use Chbp\Services\StreamCheckService;
use Chbp\Validation\ExternalStreamUrlValidator;

$tests=[];$test=static function(string $name,callable $fn)use(&$tests):void{$tests[$name]=$fn;};
$test('password policy accepts strong password',fn()=>Validator::password('Chbp2026!'));
$test('password policy rejects weak password',fn()=>!Validator::password('password'));
$test('language whitelist',fn()=>Validator::language('ru')&&!Validator::language('de'));
$test('production URL validation',fn()=>Validator::url('https://live.example.com/live/TV/index.m3u8'));
$test('CSRF token is stable and random',function(){$_SESSION=[];$a=Csrf::token();return strlen($a)===64&&Csrf::verify($a);});
$test('viewer permission is server side',function(){$_SESSION['user']=['role'=>'viewer','tenant_id'=>7];return Permission::allows('dashboard.view')&&!Permission::allows('users.manage')&&Permission::tenantId()===7;});
$test('channel rejects invalid HLS URL',fn()=>isset(AdminValidators::validate('channels',['slug'=>'tv','short_name'=>'TV','default_language'=>'fr','timezone'=>'Africa/Kinshasa','production_hls_url'=>'javascript:bad'])['production_hls_url']));
$test('program rejects inverted schedule',fn()=>isset(AdminValidators::validate('programs',['channel_id'=>1,'start_at'=>'2026-08-02 12:00:00','end_at'=>'2026-08-02 11:00:00','status'=>'scheduled'])['end_at']));
$test('published replay requires video',fn()=>isset(AdminValidators::validate('replays',['slug'=>'journal','video_type'=>'hls','status'=>'published','original_language'=>'fr'])['video_url']));
$test('category rejects invalid color',fn()=>isset(AdminValidators::validate('categories',['slug'=>'news','status'=>'active','color'=>'red'])['color']));
$test('stream checker rejects file protocol',fn()=>(new StreamCheckService())->check('file:///etc/passwd')['status']==='misconfigured');
$test('stream checker rejects localhost SSRF',fn()=>(new StreamCheckService())->check('https://127.0.0.1/private/index.m3u8')['status']==='misconfigured');
$test('stream checker rejects plain HTTP in production',fn()=>(new StreamCheckService())->check('http://example.com/live/index.m3u8')['status']==='misconfigured');
$test('external stream rejects localhost SSRF',fn()=>ExternalStreamUrlValidator::error('https://127.0.0.1/live/index.m3u8',false)!==null);
$test('external stream rejects unsafe protocol',fn()=>ExternalStreamUrlValidator::error('file:///etc/passwd',false)!==null);
$test('external stream accepts HTTPS HLS syntax',fn()=>ExternalStreamUrlValidator::error('https://cdn.example.com/live/index.m3u8',false)===null);
$test('pending external channel fields validate',fn()=>AdminValidators::validate('channels',['slug'=>'public-tv','name'=>'Public TV','short_name'=>'PTV','default_language'=>'fr','timezone'=>'Africa/Kinshasa','stream_url'=>'https://google.com/live/index.m3u8','stream_type'=>'hls','stream_status'=>'unknown','source_type'=>'external_public','rights_status'=>'pending_review'])===[]);
$failed=0;foreach($tests as $name=>$fn){try{$ok=(bool)$fn();}catch(Throwable $e){$ok=false;}echo($ok?'PASS':'FAIL')." {$name}\n";if(!$ok)$failed++;}echo count($tests)." tests, {$failed} failure(s)\n";exit($failed?1:0);
