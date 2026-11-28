<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;
use Chbp\Middleware\Permission;
use Chbp\Repositories\AdminRepository;
use Chbp\Security\Csrf;
use Chbp\Services\AuditService;
use Chbp\Services\ScheduleService;
use Chbp\Support\Flash;
use Chbp\Support\Response;
use Chbp\Validation\AdminValidators;
use PDO;

final class CrudController {
    private const PERMISSIONS=['channels'=>'channels.manage','programs'=>'programs.manage','replays'=>'replays.manage','news'=>'news.manage','categories'=>'categories.manage','users'=>'users.manage'];
    private const FIELDS=[
        'channels'=>['slug','name','short_name','description','country_code','language','category_id','logo_url','default_language','status','local_hls_url','production_hls_url','stream_url','stream_type','source_type','source_name','source_url','external_id','rights_status','stream_status','availability_status','is_visible','is_featured','web_player_url','timezone','display_order'],
        'programs'=>['channel_id','category_id','presenter','start_at','end_at','timezone','thumbnail','status','replay_id','is_featured'],
        'replays'=>['channel_id','program_id','category_id','slug','video_type','video_url','thumbnail','banner','duration_seconds','broadcast_at','published_at','available_from','available_until','presenter','season_number','episode_number','is_featured','is_popular','is_premium','status','original_language'],
        'news'=>['category_id','slug','image','published_at','status','is_featured'],
        'categories'=>['slug','icon','color','display_order','status'],
        'users'=>['full_name','email','role','status','preferred_language','must_change_password'],
    ];
    public function __construct(private PDO $db,private AdminRepository $repo,private AuditService $audit){}
    public function index(string $module):never {$this->guard($module);$result=$this->repo->list($module,$this->tenant(),$_GET);Response::view('admin/crud/index',['module'=>$module]+$result);}
    public function create(string $module):never {$this->guard($module);Response::view('admin/crud/form',['module'=>$module,'item'=>[],'errors'=>[],'creating'=>true]);}
    public function store(string $module):never {$this->guard($module);Csrf::enforce();$data=$this->data($module,true);$errors=AdminValidators::validate($module,$data,true);if($errors)Response::view('admin/crud/form',compact('module','data','errors')+['item'=>$data,'creating'=>true],422);if($module==='programs'&&(new ScheduleService($this->db))->hasConflict($this->tenant(),(int)$data['channel_id'],$data['start_at'],$data['end_at']))Response::view('admin/crud/form',['module'=>$module,'item'=>$data,'errors'=>['start_at'=>'Ce crÃ©neau chevauche un programme actif.'],'creating'=>true],422);$id=$this->repo->create($module,$this->tenant(),$data);$this->audit->record($this->tenant(),'create',$module,$id,[],$data);Flash::set('success','Enregistrement effectuÃ© avec succÃ¨s.');$this->redirect("/admin/$module/$id");}
    public function show(string $module,int $id):never {$this->guard($module);$item=$this->find($module,$id);Response::view('admin/crud/show',compact('module','item'));}
    public function edit(string $module,int $id):never {$this->guard($module);$item=$this->find($module,$id);Response::view('admin/crud/form',['module'=>$module,'item'=>$item,'errors'=>[],'creating'=>false]);}
    public function update(string $module,int $id):never {$this->guard($module);Csrf::enforce();$old=$this->find($module,$id);$data=$this->data($module,false);$errors=AdminValidators::validate($module,$data,false);if($module==='replays'&&((isset($data['video_url'])&&$data['video_url']!==$old['video_url'])||(isset($data['video_type'])&&$data['video_type']!==$old['video_type'])))$errors['video_url']='Créez une nouvelle rediffusion pour remplacer le fichier original.';if($module==='replays'&&($data['status']??$old['status'])==='published'&&(($old['media_verified_at']??null)===null||($old['rights_confirmed_at']??null)===null))$errors['status']='Le média et ses droits doivent être vérifiés avant publication.';if($errors)Response::view('admin/crud/form',['module'=>$module,'item'=>$data+['id'=>$id],'errors'=>$errors,'creating'=>false],422);if($module==='programs'&&(new ScheduleService($this->db))->hasConflict($this->tenant(),(int)$data['channel_id'],$data['start_at'],$data['end_at'],$id))Response::view('admin/crud/form',['module'=>$module,'item'=>$data+['id'=>$id],'errors'=>['start_at'=>'Ce crÃ©neau chevauche un programme actif.'],'creating'=>false],422);$this->repo->update($module,$this->tenant(),$id,$data);$this->audit->record($this->tenant(),'update',$module,$id,$old,$data);Flash::set('success','Enregistrement effectuÃ© avec succÃ¨s.');$this->redirect("/admin/$module/$id");}
    public function archive(string $module,int $id,bool $restore):never {$this->guard($module);Csrf::enforce();$old=$this->find($module,$id);$this->repo->archive($module,$this->tenant(),$id,$restore);$this->audit->record($this->tenant(),$restore?'restore':'archive',$module,$id,$old,[]);Flash::set('success',$restore?'Ã‰lÃ©ment restaurÃ©.':'Ã‰lÃ©ment archivÃ©.');$this->redirect("/admin/$module");}
    private function data(string $module,bool $creating):array {$out=[];foreach(self::FIELDS[$module]??[] as $f)$out[$f]=is_string($_POST[$f]??null)?trim($_POST[$f]):($_POST[$f]??null);foreach(['is_featured','is_popular','is_premium','must_change_password','is_visible'] as $b)if(in_array($b,self::FIELDS[$module]??[],true))$out[$b]=isset($_POST[$b])?1:0;if($module==='users'&&$creating){$out['password_hash']=password_hash($_POST['password']??'',PASSWORD_DEFAULT);}$out=array_filter($out,static fn($v)=>$v!==''&&$v!==null);return $out;}
    private function guard(string $module):void {
        if ($module === 'users' && isset($_SESSION['user']['id'])) {
            $statement=$this->db->prepare('SELECT role,status,tenant_id FROM users WHERE id=?');
            $statement->execute([(int)$_SESSION['user']['id']]);$actor=$statement->fetch(PDO::FETCH_ASSOC);
            if (!$actor || $actor['status'] !== 'active') Response::view('errors/403',[],403);
            $_SESSION['user']['role']=$actor['role'];$_SESSION['user']['tenant_id']=(int)$actor['tenant_id'];
            $currentRole=null;
            if (preg_match('#^/admin/users/(\d+)#', parse_url($_SERVER['REQUEST_URI']??'',PHP_URL_PATH)??'', $match)) {
                $target=$this->repo->find('users',(int)$actor['tenant_id'],(int)$match[1]);
                if (!$target) Response::view('errors/404',[],404);
                $currentRole=$target['role'];
            }
            $requested=is_string($_POST['role']??null)?$_POST['role']:null;
            if (!\Chbp\Security\UserRolePolicy::allows($actor['role'],$currentRole,$requested)) Response::view('errors/403',[],403);
        }
        Permission::enforce(self::PERMISSIONS[$module]??'forbidden');
    }
    private function tenant():int {return Permission::tenantId();}
    private function find(string $module,int $id):array {return $this->repo->find($module,$this->tenant(),$id)??Response::view('errors/404',[],404);}
    private function redirect(string $url):never {header('Location: '.$url, true,303);exit;}
}
