<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;

use Chbp\Middleware\Permission;
use Chbp\Repositories\AppReleaseRepository;
use Chbp\Security\Csrf;
use Chbp\Services\AppReleaseStorage;
use Chbp\Services\AppReleaseChunkUpload;
use Chbp\Services\AuditService;
use Chbp\Services\UploadService;
use Chbp\Support\Response;
use PDO;
use PDOException;

final class AppReleaseController {
    private AppReleaseRepository $releases;
    private AppReleaseStorage $storage;
    public function __construct(private PDO $db,private array $config,private AuditService $audit) {
        $this->releases=new AppReleaseRepository($db);
        $settings=$config['app_releases'];
        $this->storage=new AppReleaseStorage($settings['private_root'],$settings['staging_root'],$settings['public_root']);
    }

    public function index(?string $error=null,int $status=200):never {
        Permission::enforce('app_releases.manage');header('Cache-Control: no-store, private');
        $tenant=Permission::tenantId();$items=$this->releases->adminList($tenant);
        foreach($items as &$item)$item['available']=$this->storage->available($item);unset($item);
        $stats=$this->releases->stats($tenant);
        $latest=['android'=>$this->releases->latest($tenant,'android'),'windows'=>$this->releases->latest($tenant,'windows')];
        foreach($latest as &$item){if($item!==null)$item['available']=$this->storage->available($item);}unset($item);
        $limits=['php_upload'=>ini_get('upload_max_filesize'),'php_post'=>ini_get('post_max_size'),'max_mb'=>(int)($this->config['app_releases']['max_bytes']/1048576)];
        Response::view('admin/app_releases/index',compact('items','stats','latest','limits','error'),$status);
    }

    public function import(bool $staged=false):never {
        Permission::enforce('app_releases.manage');header('Cache-Control: no-store, private');
        if(UploadService::postMaxExceeded())$this->fail('Le fichier dépasse la limite PHP post_max_size.',413);
        Csrf::enforce();$tenant=Permission::tenantId();
        try {
            $metadata=$this->details();
            $max=(int)$this->config['app_releases']['max_bytes'];
            $file=$staged?$this->storage->staged((string)($_POST['staged_name']??''),$metadata['platform'],$max):$this->storage->uploaded($_FILES['installer']??[],$metadata['platform'],$max);
            $id=$this->createDraft($tenant,$metadata,$file);
            if(str_contains((string)($_SERVER['HTTP_ACCEPT']??''),'application/json'))Response::json(['id'=>$id,'status'=>'draft','sha256'=>$file['sha256'],'file_size'=>$file['file_size']]);
            header('Location: /admin/app-releases#release-'.$id,true,303);exit;
        }catch(\InvalidArgumentException $e){$this->fail($this->message($e->getMessage()),422);}
        catch(PDOException $e){$duplicate=(string)$e->getCode()==='23000';$this->fail($duplicate?'Cette plateforme, ce canal et ce numéro de build existent déjà.':'La version n’a pas pu être enregistrée dans la base.',$duplicate?409:500);}
        catch(\RuntimeException $e){$this->fail($this->message($e->getMessage()),500);}
    }

    public function chunk():never {
        Permission::enforce('app_releases.manage');header('Cache-Control: no-store, private');
        if(UploadService::postMaxExceeded())$this->fail('Ce bloc dépasse la limite PHP post_max_size. Utilisez le dépôt SFTP.',413);
        Csrf::enforce();$tenant=Permission::tenantId();$user=(int)($_SESSION['user']['id']??0);
        try {
            if($user<1)throw new \InvalidArgumentException('CHUNK_SESSION_MISMATCH');
            $metadata=$this->details();
            $chunks=new AppReleaseChunkUpload($this->config['app_releases']['staging_root'],$this->storage);
            $result=$chunks->append($_FILES['chunk']??[],$_POST,$metadata,$tenant,$user,(int)$this->config['app_releases']['max_bytes']);
            if(!isset($result['file']))Response::json(['next_index'=>$result['next_index'],'received'=>$result['received']]);
            $id=$this->createDraft($tenant,$metadata,$result['file']);
            Response::json(['id'=>$id,'status'=>'draft','sha256'=>$result['file']['sha256'],'file_size'=>$result['file']['file_size']]);
        }catch(\InvalidArgumentException $e){$this->fail($this->message($e->getMessage()),422);}
        catch(PDOException $e){$duplicate=(string)$e->getCode()==='23000';$this->fail($duplicate?'Cette plateforme, ce canal et ce numéro de build existent déjà.':'La version n’a pas pu être enregistrée dans la base.',$duplicate?409:500);}
        catch(\RuntimeException $e){$this->fail($this->message($e->getMessage()),500);}
    }

    private function details():array {
        $platform=(string)($_POST['platform']??'');
        $version=trim((string)($_POST['version_name']??''));
        $build=filter_var($_POST['build_number']??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>1,'max_range'=>2147483647]]);
        $channel=(string)($_POST['channel']??'stable');
        $notes=trim((string)($_POST['release_notes']??''));
        $minimum=trim((string)($_POST['minimum_os_version']??''));
        if(!in_array($platform,['android','windows'],true)||!preg_match('/^(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)$/D',$version)||$build===false||!in_array($channel,['stable','beta'],true)||mb_strlen($notes)<10||mb_strlen($notes)>5000||mb_strlen($minimum)>80)throw new \InvalidArgumentException('FORM_INVALID');
        if($platform==='windows'&&($_POST['installer_confirmed']??'')!=='1')throw new \InvalidArgumentException('INSTALLER_CONFIRMATION_REQUIRED');
        return ['platform'=>$platform,'version_name'=>$version,'build_number'=>$build,'channel'=>$channel,'release_notes'=>$notes,'minimum_os_version'=>$minimum?:null];
    }

    private function createDraft(int $tenant,array $metadata,array $file):int {
        $metadata['file_name']='SmartDTM-'.$metadata['version_name'].'-'.$metadata['build_number'].'-'.$metadata['platform'].'.'.($metadata['platform']==='android'?'apk':'exe');
        $metadata['storage_key']=$file['storage_key'];$metadata['file_size']=$file['file_size'];$metadata['sha256']=$file['sha256'];
        $metadata['created_by']=(int)($_SESSION['user']['id']??0)?:null;
        try {$id=$this->releases->create($tenant,$metadata);}
        catch(\Throwable $e){$this->storage->discard($file['storage_key']);throw $e;}
        $this->audit->record($tenant,'create','smartdtm_app_release',$id,[],['platform'=>$metadata['platform'],'version'=>$metadata['version_name'],'build'=>$metadata['build_number'],'sha256'=>$file['sha256'],'status'=>'draft']);
        return $id;
    }

    public function action(int $id,string $action):never {
        Permission::enforce('app_releases.manage');Csrf::enforce();header('Cache-Control: no-store, private');
        $tenant=Permission::tenantId();$item=$this->releases->find($tenant,$id);
        if(!$item)Response::view('errors/404',[],404);
        if($action==='publish'||$action==='rollback'){
            try {$path=$this->storage->path((string)$item['storage_key']);}
            catch(\Throwable){$this->fail('Le fichier de cette version est introuvable.',409);}
            if(filesize($path)!==(int)$item['file_size']||!hash_equals((string)$item['sha256'],(string)hash_file('sha256',$path)))$this->fail('Intégrité du fichier non confirmée.',409);
        }
        $ok=match($action){'publish'=>$this->releases->publish($tenant,$id),'archive'=>$this->releases->archive($tenant,$id),'rollback'=>$this->releases->rollback($tenant,$id),default=>false};
        if(!$ok)$this->fail('Cette opération est incompatible avec le statut ou la version actuelle.',409);
        $this->audit->record($tenant,$action,'smartdtm_app_release',$id,['status'=>$item['status']],['status'=>$action==='archive'?'archived':'published']);
        header('Location: /admin/app-releases#release-'.$id,true,303);exit;
    }

    private function fail(string $message,int $status):never {
        if(str_contains((string)($_SERVER['HTTP_ACCEPT']??''),'application/json'))Response::error('APP_RELEASE_INVALID',$message,$status);
        $this->index($message,$status);
    }

    private function message(string $code):string {
        return match($code){
            'PHP_LIMIT'=>'La taille dépasse la limite PHP du serveur.',
            'PARTIAL_UPLOAD'=>'Le transfert a été interrompu. Réessayez.',
            'TMP_DIR_MISSING','TMP_WRITE_FAILED'=>'Le dossier temporaire PHP est indisponible.',
            'FILE_SIZE_INVALID'=>'Le fichier est trop petit, incomplet ou dépasse la limite configurée.',
            'FILE_EXTENSION_INVALID'=>'L’extension du fichier ne correspond pas à la plateforme sélectionnée.',
            'APK_STRUCTURE_INVALID'=>'La structure du fichier APK est invalide.',
            'INSTALLER_STRUCTURE_INVALID'=>'Le fichier Windows n’est pas un installateur EXE reconnaissable.',
            'INSTALLER_CONFIRMATION_REQUIRED'=>'Confirmez que le fichier Windows est un installateur complet.',
            'STAGED_NAME_INVALID'=>'Nom de fichier SFTP invalide.',
            'FORM_INVALID'=>'Vérifiez la plateforme, la version, le numéro de build et les notes.',
            'CHUNK_REQUEST_INVALID','CHUNK_SIZE_INVALID'=>'Bloc de transfert invalide. Sélectionnez de nouveau le fichier.',
            'CHUNK_SESSION_MISSING','CHUNK_SESSION_EXPIRED','CHUNK_SESSION_MISMATCH'=>'Session de transfert expirée ou modifiée. Recommencez l’envoi.',
            'CHUNK_ORDER_INVALID'=>'Un bloc de transfert manque. Réessayez l’envoi.',
            default=>'Le fichier n’a pas pu être importé. Vérifiez le stockage et les journaux du serveur.',
        };
    }
}
