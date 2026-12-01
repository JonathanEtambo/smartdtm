<?php
declare(strict_types=1);
namespace Chbp\Controllers;

use Chbp\Middleware\Permission;
use Chbp\Services\MemberAuthService;
use Chbp\Services\GuestMediaGrant;
use Chbp\Services\VideoStoragePaths;
use Chbp\Support\RateLimiter;
use Chbp\Support\Response;
use PDO;

final class MemberMediaController {
    private MemberAuthService $auth;
    public function __construct(private PDO $db,private array $config){$this->auth=new MemberAuthService($db);}

    public function account(string $action,string $method,int $tenant):never {
        header('Cache-Control: no-store, private');
        $this->https();
        $ip=(string)($_SERVER['REMOTE_ADDR']??'unknown');
        if(in_array($action,['register','login'],true)){
            $this->checkBrowserOrigin(false);
            if($method!=='POST')Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
            if(!RateLimiter::allow('member-'.$action.':'.$tenant.':'.$ip,$action==='register'?4:8,3600,dirname(__DIR__,2).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
            if((int)($_SERVER['CONTENT_LENGTH']??0)>2048)Response::error('VALIDATION_ERROR','Requête trop grande.',422);
            $body=json_decode(file_get_contents('php://input',false,null,0,2049)?:'',true);
            if(!is_array($body)||!is_string($body['email']??null)||!is_string($body['password']??null)||($action==='register'&&!is_string($body['display_name']??null)))Response::error('VALIDATION_ERROR','Identifiants invalides.',422);
            try{$result=$action==='register'?$this->auth->register($tenant,$body['email'],$body['password'],(string)($body['display_name']??'')):$this->auth->login($tenant,$body['email'],$body['password']);}
            catch(\InvalidArgumentException $e){Response::error('VALIDATION_ERROR',$e->getMessage()==='DISPLAY_NAME_INVALID'?'Nom d’affichage invalide (2 à 120 caractères).':'E-mail ou mot de passe invalide. Utilisez au moins 12 caractères.',422);}
            catch(\DomainException){Response::error('AUTH_FAILED','Inscription ou connexion impossible avec ces identifiants.',401);}
            catch(\PDOException $e){
                if(in_array((int)($e->errorInfo[1]??0),[1054,1146],true)){
                    error_log('smartdtm_member_schema_not_ready driver_code='.(int)$e->errorInfo[1]);
                    Response::error('MEMBER_SCHEMA_NOT_READY','Le schéma My DTM du serveur doit être mis à jour.',503);
                }
                throw $e;
            }
            setcookie('smartdtm_member_media',$result['access_token'],['expires'=>time()+7*86400,'path'=>'/api/v1/','secure'=>$this->secureRequest(),'httponly'=>true,'samesite'=>'Lax']);
            Response::json($result,$action==='register'?201:200);
        }
        if($method!=='GET'&&$method!=='POST')Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
        $bearer=$this->bearer();$token=$bearer?:$this->mediaCookie();$member=$this->auth->authenticate($tenant,$token);
        if(!$member)Response::error('UNAUTHORIZED','Connexion requise.',401);
        if($bearer===''&&$method==='POST')$this->checkBrowserOrigin(true);
        if($action==='me'&&$method==='GET'){
            $s=$this->db->prepare('SELECT photo_url,thoughts_role,thoughts_publish_enabled,created_at FROM smartdtm_members WHERE id=? AND tenant_id=? LIMIT 1');$s->execute([(int)$member['id'],$tenant]);$profile=$s->fetch(PDO::FETCH_ASSOC)?:[];
            Response::json(['id'=>(int)$member['id'],'tenant_id'=>$tenant,'email'=>$member['email'],'display_name'=>$member['display_name'],'photo_url'=>$profile['photo_url']??null,'thoughts_role'=>$profile['thoughts_role']??'member','can_publish_thoughts'=>in_array($profile['thoughts_role']??'member',['pastor','leader'],true)&&(int)($profile['thoughts_publish_enabled']??0)===1,'created_at'=>$profile['created_at']??null]);
        }
        if($action==='profile'&&$method==='POST'){
            $body=$this->accountBody();
            if(!is_string($body['display_name']??null))Response::error('VALIDATION_ERROR','Nom invalide.',422);
            try{Response::json($this->auth->updateProfile($tenant,(int)$member['id'],$body['display_name']));}
            catch(\InvalidArgumentException){Response::error('VALIDATION_ERROR','Nom invalide.',422);}
        }
        if($action==='password'&&$method==='POST'){
            if(!RateLimiter::allow('member-password:'.$tenant.':'.$member['id'].':'.$ip,5,3600,dirname(__DIR__,2).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
            $body=$this->accountBody();
            if(!is_string($body['old_password']??null)||!is_string($body['new_password']??null))Response::error('VALIDATION_ERROR','Mot de passe invalide.',422);
            try{$this->auth->changePassword($tenant,(int)$member['id'],$body['old_password'],$body['new_password'],$token);}
            catch(\InvalidArgumentException){Response::error('VALIDATION_ERROR','Le nouveau mot de passe doit comporter au moins 12 caractères.',422);}
            catch(\DomainException){Response::error('AUTH_FAILED','Mot de passe actuel incorrect.',401);}
            Response::json(['changed'=>true]);
        }
        if($action==='logout'&&$method==='POST'){$this->auth->revoke($tenant,$token);setcookie('smartdtm_member_media','',['expires'=>time()-3600,'path'=>'/api/v1/','secure'=>$this->secureRequest(),'httponly'=>true,'samesite'=>'Lax']);Response::json(['revoked'=>true]);}
        Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
    }

    public function media(int $tenant,int $id,bool $download=false,bool $admin=false):never {
        header('Cache-Control: private, no-store');$this->https();
        if(!(bool)($this->config['vod']['secure_media']??false))Response::error('MEDIA_NOT_READY','Distribution protégée indisponible.',503);
        if($admin){Permission::enforce('replays.manage');if(Permission::tenantId()!==$tenant)Response::error('FORBIDDEN','Accès refusé.',403);}
        elseif(!$this->auth->authenticate($tenant,$this->bearer()?:$this->mediaCookie())){
            if(!$this->guest()->permits($this->bearer()?:$this->guestCookie($download),$tenant,$id,$download))Response::error('UNAUTHORIZED','Accès média expiré ou non autorisé.',401);
            $ip=(string)($_SERVER['REMOTE_ADDR']??'unknown');
            if(!RateLimiter::allow('guest-media:'.$tenant.':'.$ip,3600,3600,dirname(__DIR__,2).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
        }
        $row=$this->eligibleMedia($tenant,$id,$admin);
        if($download&&!(bool)$row['download_allowed'])Response::error('DOWNLOAD_FORBIDDEN','Téléchargement non autorisé.',403);
        $file=$this->verifiedFile($tenant,$row);
        $size=filesize($file);
        $start=0;$end=$size-1;$partial=false;
        $range=(string)($_SERVER['HTTP_RANGE']??'');
        if($range!==''){
            if(!preg_match('/^bytes=(\d*)-(\d*)$/D',$range,$m)||($m[1]===''&&$m[2]===''))$this->rangeError($size);
            if($m[1]===''){$suffix=(int)$m[2];if($suffix<1)$this->rangeError($size);$start=max(0,$size-$suffix);}
            else{$start=(int)$m[1];if($start>=$size)$this->rangeError($size);if($m[2]!==''){$end=(int)$m[2];if($end<$start)$this->rangeError($size);$end=min($end,$size-1);}}
            $partial=true;
        }
        $length=$end-$start+1;
        http_response_code($partial?206:200);
        header('Content-Type: video/mp4');header('X-Content-Type-Options: nosniff');header('Accept-Ranges: bytes');header('Content-Length: '.$length);
        if($partial)header('Content-Range: bytes '.$start.'-'.$end.'/'.$size);
        header('Content-Disposition: '.($download?'attachment':'inline').'; filename="smartdtm-'.$id.'.mp4"');
        if(($_SERVER['REQUEST_METHOD']??'GET')==='HEAD')exit;
        $stream=fopen($file,'rb');if($stream===false)exit;
        try{if(fseek($stream,$start)!==0)exit;$remaining=$length;while($remaining>0&&!connection_aborted()){$chunk=fread($stream,min(65536,$remaining));if($chunk===false||$chunk==='')break;echo $chunk;$remaining-=strlen($chunk);flush();}}
        finally{fclose($stream);}exit;
    }

    private function eligibleMedia(int $tenant,int $id,bool $admin):array {
        $where=$admin?'r.status IN ("draft","scheduled","published","unpublished")':'r.status="published" AND (r.published_at IS NULL OR r.published_at<=UTC_TIMESTAMP()) AND (r.available_until IS NULL OR r.available_until>UTC_TIMESTAMP())';
        $s=$this->db->prepare('SELECT r.id,r.video_url,r.download_allowed,r.output_file_bytes FROM replays r WHERE r.id=:id AND r.tenant_id=:tenant AND '.$where.' AND r.encoding_status="ready" AND r.video_type="mp4" AND r.media_verified_at IS NOT NULL AND r.rights_confirmed_at IS NOT NULL AND r.deleted_at IS NULL LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);$row=$s->fetch(PDO::FETCH_ASSOC);
        if(!$row)Response::error('RESOURCE_NOT_FOUND','Média indisponible.',404);
        return $row;
    }
    private function verifiedFile(int $tenant,array $row):string {
        $url=(string)$row['video_url'];
        if(!preg_match('#^/uploads/replays/'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.mp4$#D',$url))Response::error('RESOURCE_NOT_FOUND','Média indisponible.',404);
        $root=(string)$this->config['vod']['protected_root'];
        try{$file=VideoStoragePaths::existingFile($root,rtrim($root,'/\\').str_replace('/',DIRECTORY_SEPARATOR,$url));}
        catch(\Throwable){Response::error('RESOURCE_NOT_FOUND','Média indisponible.',404);}
        $size=filesize($file);if($size===false||$size<1||!is_readable($file)||($row['output_file_bytes']!==null&&(int)$row['output_file_bytes']!==$size))Response::error('RESOURCE_NOT_FOUND','Média indisponible.',404);
        return $file;
    }

    public function guestAccess(int $tenant,int $id,string $method):never {
        header('Cache-Control: no-store, private');$this->https();
        if($method!=='POST')Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
        if(!(bool)($this->config['vod']['secure_media']??false))Response::error('MEDIA_NOT_READY','Distribution protégée indisponible.',503);
        $ip=(string)($_SERVER['REMOTE_ADDR']??'unknown');
        if(!RateLimiter::allow('guest-grant:'.$tenant.':'.$ip,60,3600,dirname(__DIR__,2).'/storage/cache/rate-limit'))Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
        if((int)($_SERVER['CONTENT_LENGTH']??0)>512)Response::error('VALIDATION_ERROR','Requête invalide.',422);
        $body=json_decode(file_get_contents('php://input',false,null,0,513)?:'',true);
        $action=$body['action']??null;
        if(!is_array($body)||!in_array($action,['stream','download'],true))Response::error('VALIDATION_ERROR','Action invalide.',422);
        $download=$action==='download';
        $row=$this->eligibleMedia($tenant,$id,false);
        if($download&&!(bool)$row['download_allowed'])Response::error('DOWNLOAD_FORBIDDEN','Téléchargement non autorisé.',403);
        $this->verifiedFile($tenant,$row);
        $grant=$this->guest()->issue($tenant,$id,$download);
        setcookie($download?'smartdtm_guest_download':'smartdtm_guest_media',$grant['access_token'],['expires'=>time()+43200,'path'=>'/api/v1/media/','secure'=>true,'httponly'=>true,'samesite'=>'Lax']);
        Response::json($grant);
    }

    private function guest():GuestMediaGrant {
        $key=(string)($this->config['vod']['share_key']??'');
        if(!preg_match('/^[a-f0-9]{64}$/iD',$key))Response::error('MEDIA_NOT_READY','Distribution protégée indisponible.',503);
        return new GuestMediaGrant($key);
    }
    private function accountBody():array {
        if((int)($_SERVER['CONTENT_LENGTH']??0)>2048)Response::error('VALIDATION_ERROR','Requête trop grande.',422);
        $body=json_decode(file_get_contents('php://input',false,null,0,2049)?:'',true);
        if(!is_array($body))Response::error('VALIDATION_ERROR','Requête invalide.',422);
        return $body;
    }
    private function guestCookie(bool $download):string {
        $value=$_COOKIE[$download?'smartdtm_guest_download':'smartdtm_guest_media']??'';
        return is_string($value)&&preg_match('/^[a-f0-9]{106}$/D',$value)?$value:'';
    }

    private function bearer():string {
        $header=(string)($_SERVER['HTTP_AUTHORIZATION']??$_SERVER['REDIRECT_HTTP_AUTHORIZATION']??'');
        if($header===''&&function_exists('getallheaders'))foreach(getallheaders() as $name=>$value)if(strtolower($name)==='authorization'){$header=(string)$value;break;}
        return preg_match('/^Bearer ([a-f0-9]{64}|[a-f0-9]{106})$/D',$header,$m)?$m[1]:'';
    }
    private function mediaCookie():string {
        $value=$_COOKIE['smartdtm_member_media']??'';
        return is_string($value)&&preg_match('/^[a-f0-9]{64}$/D',$value)?$value:'';
    }
    private function checkBrowserOrigin(bool $cookieWrite):void {
        $origin=(string)($_SERVER['HTTP_ORIGIN']??'');
        $allowed=[];foreach([(string)($this->config['url']??''),(string)($this->config['vod']['site_url']??'')] as $url){$parts=parse_url($url);if(is_array($parts)&&isset($parts['scheme'],$parts['host']))$allowed[]=strtolower($parts['scheme'].'://'.$parts['host'].(isset($parts['port'])?':'.$parts['port']:''));}
        if($origin!==''&&!in_array(strtolower($origin),$allowed,true))Response::error('FORBIDDEN','Origine non autorisée.',403);
        if($cookieWrite&&($origin===''||($_SERVER['HTTP_X_REQUESTED_WITH']??'')!=='XMLHttpRequest'))Response::error('FORBIDDEN','Requête Web non autorisée.',403);
    }
    private function https():void {
        if(($this->config['environment']??'production')==='production'&&!in_array(strtolower((string)($_SERVER['HTTPS']??'')),['on','1'],true))Response::error('HTTPS_REQUIRED','Connexion sécurisée requise.',403);
    }
    private function secureRequest():bool {return in_array(strtolower((string)($_SERVER['HTTPS']??'')),['on','1'],true);}
    private function rangeError(int $size):never {header('Content-Range: bytes */'.$size);Response::error('RANGE_INVALID','Plage invalide.',416);}
}
