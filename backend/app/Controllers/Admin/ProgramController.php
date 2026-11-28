<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;

use Chbp\Middleware\Permission;
use Chbp\Security\Csrf;
use Chbp\Services\AuditService;
use Chbp\Support\Flash;
use Chbp\Support\Response;
use DateTimeImmutable;
use DateTimeZone;
use PDO;

final class ProgramController {
    public function __construct(private PDO $db, private AuditService $audit) {}

    public function form(?int $id=null,array $item=[],array $errors=[]):never {
        Permission::enforce('programs.manage');
        if($id!==null && !$item){
            $s=$this->db->prepare('SELECT p.*,t.title,t.description FROM programs p LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code="fr" WHERE p.id=:id AND p.tenant_id=:tenant AND p.deleted_at IS NULL');
            $s->execute(['id'=>$id,'tenant'=>Permission::tenantId()]);$item=$s->fetch()?:Response::view('errors/404',[],404);
        }
        $s=$this->db->prepare('SELECT id,slug FROM categories WHERE tenant_id=:tenant AND status="active" ORDER BY display_order,id');
        $s->execute(['tenant'=>Permission::tenantId()]);
        Response::view('admin/programs/form',['item'=>$item+($id!==null?['id'=>$id]:[]),'errors'=>$errors,'categories'=>$s->fetchAll(),'editing'=>$id!==null,'timezone'=>$this->timezone(Permission::tenantId())]);
    }

    public function save(?int $id=null):never {
        Permission::enforce('programs.manage');Csrf::enforce();$tenant=Permission::tenantId();
        if($id!==null){$s=$this->db->prepare('SELECT id FROM programs WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL');$s->execute(['id'=>$id,'tenant'=>$tenant]);if(!$s->fetchColumn())Response::view('errors/404',[],404);}
        $title=trim((string)($_POST['title']??''));$description=trim((string)($_POST['description']??''));$venue=trim((string)($_POST['venue']??''));
        $status=(string)($_POST['status']??'draft');$category=(int)($_POST['category_id']??0);$errors=[];
        if($title===''||mb_strlen($title)>255)$errors['title']='Saisissez un titre de 1 à 255 caractères.';
        if(!in_array($status,['draft','scheduled','published','cancelled','completed'],true))$errors['status']='Statut invalide.';
        if($category>0){$s=$this->db->prepare('SELECT 1 FROM categories WHERE id=:id AND tenant_id=:tenant AND status="active"');$s->execute(['id'=>$category,'tenant'=>$tenant]);if(!$s->fetchColumn())$errors['category_id']='Type indisponible.';}
        $startRaw=trim((string)($_POST['start_at']??''));$endRaw=trim((string)($_POST['end_at']??''));
        $timezone=$this->timezone($tenant);$zone=new DateTimeZone($timezone);
        $start=DateTimeImmutable::createFromFormat('!Y-m-d\TH:i',$startRaw,$zone);
        if(!$start||$start->format('Y-m-d\TH:i')!==$startRaw)$errors['start_at']='Date et heure de début obligatoires.';
        $end=$endRaw!==''?DateTimeImmutable::createFromFormat('!Y-m-d\TH:i',$endRaw,$zone):($start?$start->modify('+2 hours'):false);
        if(!$end||($endRaw!==''&&$end->format('Y-m-d\TH:i')!==$endRaw)||($start&&$end<=$start))$errors['end_at']='La fin doit suivre le début.';
        $youtube=trim((string)($_POST['youtube_url']??''));$videoId=null;
        if($youtube!==''){
            $parts=parse_url($youtube);$host=strtolower((string)($parts['host']??''));$path=(string)($parts['path']??'');parse_str((string)($parts['query']??''),$query);
            if(($parts['scheme']??'')!=='https'||!in_array($host,['youtube.com','www.youtube.com','m.youtube.com','youtu.be'],true))$errors['youtube_url']='Utilisez un lien HTTPS YouTube officiel.';
            else {$videoId=$host==='youtu.be'?ltrim($path,'/'):($path==='/watch'?($query['v']??''):(preg_match('~^/(live|embed)/([^/]+)$~',$path,$m)?$m[2]:''));if(!is_string($videoId)||!preg_match('/^[A-Za-z0-9_-]{11}$/',$videoId))$errors['youtube_url']='Identifiant vidéo YouTube invalide.';}
        }
        if($errors)$this->form($id,$_POST+($id!==null?['id'=>$id]:[]),$errors);
        $this->db->beginTransaction();try{
            $values=['tenant'=>$tenant,'category'=>$category?:null,'start'=>$start->format('Y-m-d H:i:s'),'end'=>$end->format('Y-m-d H:i:s'),'timezone'=>$timezone,'status'=>$status,'venue'=>$venue?:null,'youtube'=>$videoId];
            if($id===null){$s=$this->db->prepare('INSERT INTO programs(tenant_id,channel_id,category_id,start_at,end_at,timezone,status,venue,youtube_video_id,created_by) VALUES(:tenant,NULL,:category,:start,:end,:timezone,:status,:venue,:youtube,:user)');$s->execute($values+['user'=>(int)($_SESSION['user']['id']??0)]);$id=(int)$this->db->lastInsertId();}
            else {$s=$this->db->prepare('UPDATE programs SET category_id=:category,start_at=:start,end_at=:end,timezone=:timezone,status=:status,venue=:venue,youtube_video_id=:youtube,updated_by=:user WHERE id=:id AND tenant_id=:tenant');$s->execute($values+['id'=>$id,'user'=>(int)($_SESSION['user']['id']??0)]);}
            $s=$this->db->prepare('INSERT INTO program_translations(program_id,language_code,title,description) VALUES(:id,"fr",:title,:description) ON DUPLICATE KEY UPDATE title=VALUES(title),description=VALUES(description)');
            $s->execute(['id'=>$id,'title'=>$title,'description'=>$description]);$this->db->commit();
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
        $this->audit->record($tenant,'save','programs',$id,[],['title'=>$title,'status'=>$status]);Flash::set('success','Programme enregistré.');header('Location: /admin/programs',true,303);exit;
    }
    private function timezone(int $tenant):string {
        $s=$this->db->prepare('SELECT timezone FROM tenants WHERE id=:id');$s->execute(['id'=>$tenant]);
        $value=(string)($s->fetchColumn()?:'Africa/Kinshasa');
        try{new DateTimeZone($value);return $value;}catch(\Throwable){return 'Africa/Kinshasa';}
    }
}
