<?php
declare(strict_types=1);
namespace Chbp\Controllers;

use Chbp\Services\MemberAuthService;
use Chbp\Services\ThoughtsService;
use Chbp\Services\UploadService;
use Chbp\Support\RateLimiter;
use Chbp\Support\Response;
use PDO;

final class ThoughtsController {
    private MemberAuthService $auth;
    private ThoughtsService $thoughts;
    public function __construct(private PDO $db,private array $config){$this->auth=new MemberAuthService($db);$this->thoughts=new ThoughtsService($db);}

    public function handle(string $path,string $method,int $tenant):never {
        if($path==='/api/v1/thoughts'&&$method==='GET'){
            header('Cache-Control: public, max-age=30');Response::json($this->thoughts->active($tenant));
        }
        header('Cache-Control: no-store, private');
        if(($this->config['environment']??'production')==='production'&&!in_array(strtolower((string)($_SERVER['HTTPS']??'')),['on','1'],true))Response::error('HTTPS_REQUIRED','Connexion sécurisée requise.',403);
        $header=(string)($_SERVER['HTTP_AUTHORIZATION']??$_SERVER['REDIRECT_HTTP_AUTHORIZATION']??'');
        if($header===''&&function_exists('getallheaders'))foreach(getallheaders() as $name=>$value)if(strtolower($name)==='authorization'){$header=(string)$value;break;}
        $bearer=preg_match('/^Bearer ([a-f0-9]{64})$/D',$header,$m)?$m[1]:'';
        $cookie=$_COOKIE['smartdtm_member_media']??'';
        $token=$bearer!==''?$bearer:(is_string($cookie)&&preg_match('/^[a-f0-9]{64}$/D',$cookie)?$cookie:'');
        $member=$this->auth->authenticate($tenant,$token);
        if(!$member)Response::error('UNAUTHORIZED','Connexion My DTM requise.',401);
        if($bearer===''&&in_array($method,['POST','DELETE'],true))$this->checkBrowserWrite();
        $memberId=(int)$member['id'];
        if($method==='POST'&&!RateLimiter::allow('thoughts:'.$tenant.':'.$memberId,40,3600,dirname(__DIR__,2).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
        if($path==='/api/v1/member/thoughts'&&$method==='GET')Response::json(['can_publish'=>$this->thoughts->mayPublish($tenant,$memberId),'items'=>$this->thoughts->mine($tenant,$memberId)]);
        if($path==='/api/v1/member/thoughts/image'&&$method==='POST'){
            if(!$this->thoughts->mayPublish($tenant,$memberId))Response::error('FORBIDDEN','Publication non autorisée.',403);
            $this->uploadImage($tenant,'thoughts');
        }
        if($path==='/api/v1/member/profile/photo'&&$method==='POST'){
            $this->uploadImage($tenant,'members',$memberId);
        }
        if($path==='/api/v1/member/profile/photo'&&$method==='DELETE'){
            $previous=$this->currentPhoto($tenant,$memberId);
            $this->db->prepare('UPDATE smartdtm_members SET photo_url=NULL WHERE tenant_id=? AND id=?')->execute([$tenant,$memberId]);
            $this->deletePhoto($tenant,$previous);
            Response::json(['photo_url'=>null]);
        }
        if($method==='POST'&&preg_match('#^/api/v1/member/thoughts(?:/([1-9][0-9]*))?$#D',$path,$match)){
            if((int)($_SERVER['CONTENT_LENGTH']??0)>16384)Response::error('VALIDATION_ERROR','Texte trop long.',422);
            $body=json_decode(file_get_contents('php://input',false,null,0,16385)?:'',true);
            if(!is_array($body))Response::error('VALIDATION_ERROR','Pensée invalide.',422);
            $type=$body['content_type']??null;$title=$body['title']??null;$description=$body['description']??null;$scripture=$body['scripture_reference']??null;$image=$body['image_url']??null;$status=$body['status']??null;$consent=$body['author_public_consent']??null;
            if(!in_array($type,['thought_day','thought_week'],true)||!is_string($title)||mb_strlen(trim($title))>190||!is_string($description)||mb_strlen(trim($description))<3||mb_strlen(trim($description))>5000||!is_string($scripture)||mb_strlen(trim($scripture))>190||!in_array($status,['draft','published','disabled'],true)||!is_bool($consent)||($status==='published'&&!$consent)||($image!==null&&(!is_string($image)||!preg_match('#^/uploads/thoughts/'.preg_quote((string)$tenant,'#').'/[a-f0-9]{40}\.(png|jpg|webp)$#D',$image))))Response::error('VALIDATION_ERROR','Pensée invalide.',422);
            [$starts,$ends]=ThoughtsService::period($type);
            try{$id=$this->thoughts->save($tenant,$memberId,isset($match[1])?(int)$match[1]:null,['title'=>trim($title)?:'Pensée','description'=>trim($description),'type'=>$type,'scripture'=>trim($scripture)?:null,'image'=>$image,'starts'=>$starts,'ends'=>$ends,'status'=>$status,'consent'=>$consent?1:0]);}
            catch(\DomainException){Response::error('FORBIDDEN','Publication non autorisée.',403);}
            Response::json(['id'=>$id,'status'=>$status,'starts_at'=>$starts,'ends_at'=>$ends],isset($match[1])?200:201);
        }
        Response::error('ENDPOINT_NOT_FOUND','Endpoint introuvable.',404);
    }

    private function uploadImage(int $tenant,string $kind,?int $memberId=null):never {
        if(UploadService::postMaxExceeded())Response::error('VALIDATION_ERROR','Image trop grande.',422);
        $file=$_FILES['image']??null;if(!is_array($file))Response::error('VALIDATION_ERROR','Image requise.',422);
        try{
            $relative=(new UploadService())->image($file,$tenant,dirname(__DIR__,2).'/public/uploads/'.$kind,min(5,(int)($this->config['upload']['image_mb']??5)));
            $path=dirname(__DIR__,2).'/public/uploads/'.$kind.'/'.$relative;
            $dimensions=getimagesize($path);
            if(!is_array($dimensions)||$dimensions[0]<32||$dimensions[1]<32||$dimensions[0]>5000||$dimensions[1]>5000){unlink($path);Response::error('VALIDATION_ERROR','Dimensions de l’image invalides.',422);}
            $url='/uploads/'.$kind.'/'.$relative;
            if($memberId!==null){
                $previous=$this->currentPhoto($tenant,$memberId);
                try{$this->db->prepare('UPDATE smartdtm_members SET photo_url=:photo WHERE tenant_id=:tenant AND id=:member')->execute(['photo'=>$url,'tenant'=>$tenant,'member'=>$memberId]);}
                catch(\Throwable $e){unlink($path);throw $e;}
                $this->deletePhoto($tenant,$previous);
            }
            Response::json(['image_url'=>$url,'photo_url'=>$memberId!==null?$url:null],201);
        }catch(\InvalidArgumentException){Response::error('VALIDATION_ERROR','Format JPG, PNG ou WebP requis (5 Mo maximum).',422);}
    }
    private function currentPhoto(int $tenant,int $member):?string {
        $s=$this->db->prepare('SELECT photo_url FROM smartdtm_members WHERE tenant_id=? AND id=? LIMIT 1');$s->execute([$tenant,$member]);$value=$s->fetchColumn();return is_string($value)?$value:null;
    }
    private function deletePhoto(int $tenant,?string $url):void {
        if($url===null||!preg_match('#^/uploads/members/'.preg_quote((string)$tenant,'#').'/[a-f0-9]{40}\.(png|jpg|webp)$#D',$url))return;
        $path=dirname(__DIR__,2).'/public'.$url;
        if(is_file($path)&&!is_link($path))try{if(!unlink($path))error_log('smartdtm_member_photo_cleanup_failed');}catch(\Throwable){error_log('smartdtm_member_photo_cleanup_failed');}
    }
    private function checkBrowserWrite():void {
        $origin=strtolower((string)($_SERVER['HTTP_ORIGIN']??''));$allowed=[];
        foreach([(string)($this->config['url']??''),(string)($this->config['vod']['site_url']??'')] as $url){$parts=parse_url($url);if(is_array($parts)&&isset($parts['scheme'],$parts['host']))$allowed[]=strtolower($parts['scheme'].'://'.$parts['host'].(isset($parts['port'])?':'.$parts['port']:''));}
        if($origin===''||!in_array($origin,$allowed,true)||($_SERVER['HTTP_X_REQUESTED_WITH']??'')!=='XMLHttpRequest')Response::error('FORBIDDEN','Requête Web non autorisée.',403);
    }
}
