<?php
declare(strict_types=1);
namespace Chbp\Controllers;

use Chbp\Repositories\ClientFeaturesRepository;
use Chbp\Security\Csrf;
use Chbp\Services\UploadService;
use Chbp\Services\AuditService;
use Chbp\Services\MemberAuthService;
use Chbp\Support\RateLimiter;
use Chbp\Support\Response;
use PDO;

final class ClientFeaturesController {
    private ClientFeaturesRepository $repo;
    public function __construct(private PDO $db, private array $config) {
        $this->repo = new ClientFeaturesRepository($db);
    }

    public function public(string $path, string $method, int $tenant): never {
        if ($method === 'GET') {
            header('Cache-Control: public, max-age=30');
            if ($path === '/api/v1/announcements') Response::json($this->repo->announcements($tenant));
            if ($path === '/api/v1/playlists') Response::json($this->repo->playlists($tenant));
            if (preg_match('#^/api/v1/playlists/(\d+)/videos$#D', $path, $m)) Response::json($this->repo->playlistVideos($tenant, (int)$m[1]));
            if ($path === '/api/v1/church-contact') Response::json($this->repo->contact($tenant));
            if ($path === '/api/v1/donation-methods') Response::json(['payment_enabled'=>false,'church_name'=>$this->repo->contact($tenant)['name']??null,'methods'=>$this->repo->donationMethods($tenant)]);
        }
        if ($path === '/api/v1/prayer-requests' && $method === 'POST') {
            header('Cache-Control: no-store');
            if (!str_starts_with((string)($_SERVER['HTTPS']??''), 'on') && ($this->config['environment']??'production') === 'production') Response::error('HTTPS_REQUIRED','Connexion sécurisée requise.',403);
            $authorization=(string)($_SERVER['HTTP_AUTHORIZATION']??$_SERVER['REDIRECT_HTTP_AUTHORIZATION']??'');
            if($authorization===''&&function_exists('getallheaders'))foreach(getallheaders() as $name=>$value)if(strtolower($name)==='authorization'){$authorization=(string)$value;break;}
            $token=preg_match('/^Bearer ([a-f0-9]{64})$/D',$authorization,$match)?$match[1]:'';
            $member=(new MemberAuthService($this->db))->authenticate($tenant,$token);
            if(!$member)Response::error('UNAUTHORIZED','Connexion My DTM requise.',401);
            $ip = (string)($_SERVER['REMOTE_ADDR']??'unknown');
            if (!RateLimiter::allow('prayer:'.$tenant.':'.$ip,3,3600,dirname(__DIR__,2).'/storage/cache/rate-limit')) Response::error('RATE_LIMITED','Veuillez réessayer plus tard.',429);
            if ((int)($_SERVER['CONTENT_LENGTH']??0) > 8192) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            if (!$this->repo->contact($tenant)) Response::error('RESOURCE_NOT_FOUND','Église introuvable.',404);
            $raw=file_get_contents('php://input',false,null,0,8193)?:'';
            if (strlen($raw)>8192) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            $body = json_decode($raw,true);
            if (!is_array($body) || json_last_error() !== JSON_ERROR_NONE || !empty($body['website'])) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            foreach (['message','first_name','last_name','phone','email','details'] as $field) if (isset($body[$field]) && !is_string($body[$field])) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            foreach (['confidential_requested','recontact_requested'] as $field) if (isset($body[$field]) && !is_bool($body[$field])) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            $message = trim((string)($body['message']??''));
            $firstName = trim((string)($body['first_name']??''));
            $lastName = trim((string)($body['last_name']??''));
            $phone = trim((string)($body['phone']??''));
            $email = trim((string)($body['email']??''));
            $details = trim((string)($body['details']??''));
            if (mb_strlen($message)<10 || mb_strlen($message)>3000 || mb_strlen($firstName)<1 || mb_strlen($firstName)>60 || mb_strlen($lastName)<1 || mb_strlen($lastName)>60 || !preg_match('/^\+?[0-9 ()-]{6,40}$/D',$phone) || mb_strlen($email)>255 || ($email!=='' && !filter_var($email,FILTER_VALIDATE_EMAIL)) || mb_strlen($details)>2000) Response::error('VALIDATION_ERROR','Demande invalide.',422);
            $this->repo->createPrayer($tenant,['member_id'=>(int)$member['id'],'name'=>$firstName.' '.$lastName,'phone'=>$phone,'email'=>$email?:null,'message'=>$message,'details'=>$details?:null,'confidential_requested'=>($body['confidential_requested']??false)?1:0,'recontact_requested'=>($body['recontact_requested']??false)?1:0]);
            Response::json(['received'=>true,'email_status'=>'not_configured'],201);
        }
        Response::error('ENDPOINT_NOT_FOUND','Endpoint introuvable.',404);
    }

    private function guard(string $section): int {
        $id = (int)($_SESSION['user']['id']??0);
        if ($id < 1) { header('Location: /admin/login'); exit; }
        $s = $this->db->prepare('SELECT tenant_id,role,status FROM users WHERE id=?'); $s->execute([$id]); $user = $s->fetch(PDO::FETCH_ASSOC);
        if (!$user || $user['status'] !== 'active') Response::view('errors/403',[],403);
        $church=(int)($this->config['church_tenant_id']??0);
        if($church>0&&(int)$user['tenant_id']!==$church)Response::view('errors/403',[],403);
        $roles = match ($section) {
            'announcements','playlists' => ['super_admin','tenant_admin','editor'],
            'contact','methods','donations','prayers' => ['super_admin','tenant_admin'],
            default => [],
        };
        if (!in_array($user['role'],$roles,true)) Response::view('errors/403',[],403);
        $_SESSION['user']['tenant_id'] = (int)$user['tenant_id'];
        $_SESSION['user']['role'] = $user['role'];
        return (int)$user['tenant_id'];
    }

    private function redirect(string $section): never {
        header('Location: /admin/client/'.$section, true, 303); exit;
    }
    private function audit(int $tenant,string $action,string $type,?int $id=null): void {
        (new AuditService($this->db))->record($tenant,$action,$type,$id);
    }

    public function admin(string $path, string $method): never {
        if ($path==='/admin/client/donations/export' && $method==='GET') {
            $tenant=$this->guard('donations');
            header('Cache-Control: no-store, private');
            header('Content-Type: text/csv; charset=utf-8');
            header('Content-Disposition: attachment; filename="contributions.csv"');
            $out=fopen('php://output','wb');
            fputcsv($out,['reference','type','amount','currency','status','created_at']);
            foreach ($this->repo->adminList('donations',$tenant,$_GET) as $row) {
                fputcsv($out,[$row['reference'],$row['type'],$row['amount'],$row['currency'],$row['status'],$row['created_at']]);
            }
            fclose($out); exit;
        }
        if (!preg_match('#^/admin/client/(announcements|playlists|contact|prayers|methods|donations)(?:/(\d+))?(?:/(delete|status))?$#D', $path, $m)) Response::view('errors/404',[],404);
        $section=$m[1]; $id=isset($m[2])?(int)$m[2]:null; $action=$m[3]??null;
        $tenant=$this->guard($section);
        header('Cache-Control: no-store, private');
        if ($method==='GET') {
            if ($action!==null) Response::view('errors/404',[],404);
            $item=$id!==null && in_array($section,['announcements','playlists','methods'],true) ? $this->repo->adminFind($section,$tenant,$id) : null;
            if ($id!==null && $item===null) Response::view('errors/404',[],404);
            $items=in_array($section,['announcements','playlists','prayers','methods','donations'],true)?$this->repo->adminList($section,$tenant,$_GET):[];
            $contact=$section==='contact'?$this->repo->contact($tenant):[];
            $videos=$section==='playlists'?$this->repo->videoOptions($tenant):[];
            $selected=$section==='playlists' && $id!==null?$this->repo->playlistItemIds($tenant,$id):[];
            Response::view('admin/client/index',compact('section','items','item','contact','videos','selected'));
        }
        if ($method!=='POST') Response::view('errors/404',[],404);
        Csrf::enforce();
        if ($action==='delete' && $id!==null && in_array($section,['announcements','playlists','methods'],true)) { $this->repo->remove($section,$tenant,$id); $this->audit($tenant,'delete',$section,$id); $this->redirect($section); }
        if ($section==='prayers' && $id!==null) {
            if ($action==='delete') $this->repo->deletePrayer($tenant,$id);
            elseif ($action==='status' && in_array($_POST['status']??'', ['new','received','in_prayer','closed'],true)) $this->repo->updatePrayer($tenant,$id,$_POST['status']);
            else Response::error('VALIDATION_ERROR','Statut invalide.',422);
            $this->audit($tenant,$action,'prayers',$id);
            $this->redirect($section);
        }
        if ($action!==null || $section==='donations') Response::view('errors/403',[],403);
        if ($section==='contact' && $id===null) {
            $name=trim((string)($_POST['name']??''));$description=trim((string)($_POST['description']??''));$logo=trim((string)($_POST['logo']??''));
            $address=trim((string)($_POST['address']??'')); $email=trim((string)($_POST['email']??'')); $phone=trim((string)($_POST['phone']??'')); $hours=trim((string)($_POST['hours']??'')); $website=trim((string)($_POST['website']??''));
            if ($name===''||mb_strlen($name)>190||mb_strlen($description)>2000||mb_strlen($logo)>2048||($logo!==''&&(!filter_var($logo,FILTER_VALIDATE_URL)||parse_url($logo,PHP_URL_SCHEME)!=='https'))||mb_strlen($address)>1000 || mb_strlen($email)>255 || ($email!==''&&!filter_var($email,FILTER_VALIDATE_EMAIL)) || mb_strlen($phone)>40 || ($phone!==''&&!preg_match('/^\+?[0-9 ()-]{6,40}$/D',$phone)) || mb_strlen($hours)>255 || mb_strlen($website)>2048 || ($website!==''&&(!filter_var($website,FILTER_VALIDATE_URL)||parse_url($website,PHP_URL_SCHEME)!=='https'))) Response::error('VALIDATION_ERROR','Informations de l’église invalides.',422);
            $this->repo->saveContact($tenant,['name'=>$name,'description'=>$description?:null,'logo'=>$logo?:null,'address'=>$address?:null,'email'=>$email?:null,'phone'=>$phone?:null,'hours'=>$hours?:null,'website'=>$website?:null]); $this->audit($tenant,'update','contact',$tenant); $this->redirect($section);
        }
        if ($section==='announcements') {
            if ($id!==null && !$this->repo->adminFind($section,$tenant,$id)) Response::view('errors/404',[],404);
            $title=trim((string)($_POST['title']??'')); $description=trim((string)($_POST['description']??'')); $category=trim((string)($_POST['category']??'Information'));
            $start=trim((string)($_POST['starts_at']??'')); $end=trim((string)($_POST['ends_at']??'')); $status=(string)($_POST['status']??'draft');
            $image=trim((string)($_POST['image_url']??'')); $actionUrl=trim((string)($_POST['action_url']??''));
            if (isset($_FILES['image']) && ($_FILES['image']['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_NO_FILE) {
                try { $relative=(new UploadService())->image($_FILES['image'],$tenant,dirname(__DIR__,2).'/public/uploads/announcements',(int)($this->config['upload']['image_mb']??5)); $image='/uploads/announcements/'.$relative; }
                catch (\Throwable) { Response::error('VALIDATION_ERROR','Image invalide.',422); }
            }
            if (mb_strlen($title)<3 || mb_strlen($title)>190 || mb_strlen($description)<3 || mb_strlen($description)>5000 || mb_strlen($category)>80 || !in_array($status,['draft','published','disabled'],true) || !$this->date($start) || ($end!==''&&(!$this->date($end)||$end<=$start)) || ($image!==''&&!preg_match('#^/uploads/announcements/'.preg_quote((string)$tenant,'#').'/[a-f0-9]{40}\.(png|jpg|webp)$#D',$image)) || ($actionUrl!==''&&!$this->safeAction($actionUrl))) Response::error('VALIDATION_ERROR','Annonce invalide.',422);
            $saved=$this->repo->saveAnnouncement($tenant,$id,['title'=>$title,'description'=>$description,'category'=>$category?:'Information','image_url'=>$image?:null,'action_url'=>$actionUrl?:null,'starts_at'=>str_replace('T',' ',$start).':00','ends_at'=>$end!==''?str_replace('T',' ',$end).':00':null,'display_order'=>max(-999,min(999,(int)($_POST['display_order']??0))),'status'=>$status]); $this->audit($tenant,$id===null?'create':'update',$section,$saved); $this->redirect($section);
        }
        if ($section==='playlists') {
            if ($id!==null && !$this->repo->adminFind($section,$tenant,$id)) Response::view('errors/404',[],404);
            $title=trim((string)($_POST['title']??'')); $description=trim((string)($_POST['description']??'')); $status=(string)($_POST['status']??'draft');
            $ids=is_array($_POST['video_ids']??null)?$_POST['video_ids']:[];
            if (mb_strlen($title)<3 || mb_strlen($title)>190 || mb_strlen($description)>2000 || count($ids)>100 || !in_array($status,['draft','published','disabled'],true)) Response::error('VALIDATION_ERROR','Playlist invalide.',422);
            $ids=array_values(array_unique(array_map('intval',array_filter($ids,static fn($v)=>is_scalar($v)&&ctype_digit((string)$v)))));
            $playlist=$this->repo->savePlaylist($tenant,$id,['title'=>$title,'description'=>$description?:null,'status'=>$status,'display_order'=>max(-999,min(999,(int)($_POST['display_order']??0)))]);
            $this->repo->setPlaylistVideos($tenant,$playlist,$ids); $this->audit($tenant,$id===null?'create':'update',$section,$playlist); $this->redirect($section);
        }
        if ($section==='methods') {
            if ($id!==null && !$this->repo->adminFind($section,$tenant,$id)) Response::view('errors/404',[],404);
            $label=trim((string)($_POST['label']??'')); $instructions=trim((string)($_POST['instructions']??'')); $currency=strtoupper(trim((string)($_POST['currency']??'')));
            if (mb_strlen($label)<3 || mb_strlen($label)>120 || mb_strlen($instructions)<3 || mb_strlen($instructions)>2000 || !in_array($currency,['CDF','USD'],true)) Response::error('VALIDATION_ERROR','Méthode invalide.',422);
            $saved=$this->repo->saveMethod($tenant,$id,['label'=>$label,'instructions'=>$instructions,'currency'=>$currency,'is_verified'=>isset($_POST['is_verified'])?1:0,'is_active'=>isset($_POST['is_active'])?1:0]); $this->audit($tenant,$id===null?'create':'update',$section,$saved); $this->redirect($section);
        }
        Response::view('errors/404',[],404);
    }

    private function date(string $value): bool {
        $d=\DateTimeImmutable::createFromFormat('!Y-m-d\TH:i', $value, new \DateTimeZone('UTC'));
        return $d!==false && $d->format('Y-m-d\TH:i')===$value;
    }

    private function safeAction(string $url): bool {
        return (bool)preg_match('#^/(videos|playlists)/[1-9][0-9]*$#D',$url) || (filter_var($url,FILTER_VALIDATE_URL) && parse_url($url,PHP_URL_SCHEME)==='https');
    }
}
