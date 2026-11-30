<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;
use Chbp\Middleware\Permission;use Chbp\Security\Csrf;use Chbp\Services\AuditService;use Chbp\Services\UploadService;use Chbp\Services\HostedMediaPolicy;use Chbp\Services\DirectMp4Publisher;use Chbp\Services\VideoStoragePaths;use Chbp\Support\Flash;use Chbp\Support\Response;use PDO;

final class ReplayController {
    public function __construct(private PDO $db,private AuditService $audit,private UploadService $upload,private array $config){}
    public function edit(int $id,array $input=[],array $errors=[],int $httpStatus=200):never {
        Permission::enforce('replays.manage');$tenant=Permission::tenantId();
        $s=$this->db->prepare('SELECT * FROM replays WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);$item=$s->fetch(PDO::FETCH_ASSOC);
        if(!$item)Response::view('errors/404',[],404);
        $language=(string)($item['original_language']?:'fr');
        $t=$this->db->prepare('SELECT title,COALESCE(full_description,short_description,"") description FROM replay_translations WHERE replay_id=:id AND language_code=:language LIMIT 1');
        $t->execute(['id'=>$id,'language'=>$language]);$translation=$t->fetch(PDO::FETCH_ASSOC);
        if(!$translation&&$language!=='fr'){$t->execute(['id'=>$id,'language'=>'fr']);$translation=$t->fetch(PDO::FETCH_ASSOC);}
        $item=array_replace($item,$translation?:['title'=>$item['slug'],'description'=>''],$input);
        $p=$this->db->prepare('SELECT id,title,status FROM smartdtm_vod_playlists WHERE tenant_id=:tenant ORDER BY display_order,id LIMIT 100');
        $p->execute(['tenant'=>$tenant]);$playlists=$p->fetchAll(PDO::FETCH_ASSOC);
        $links=$this->db->prepare('SELECT playlist_id FROM smartdtm_vod_playlist_items WHERE tenant_id=:tenant AND replay_id=:id');
        $links->execute(['tenant'=>$tenant,'id'=>$id]);
        $selectedPlaylists=array_key_exists('playlist_ids',$input)?array_map('intval',(array)$input['playlist_ids']):array_map('intval',$links->fetchAll(PDO::FETCH_COLUMN));
        $siteUrl=(string)($this->config['vod']['site_url']??'https://live.fermekilo6.com');
        $thumbnail=(string)($item['thumbnail']??'');
        $thumbnailUrl=$thumbnail===''?null:(filter_var($thumbnail,FILTER_VALIDATE_URL)?$thumbnail:rtrim($siteUrl,'/').'/'.ltrim($thumbnail,'/'));
        $videoUrl=(string)($item['video_url']??'');
        $videoPreviewUrl=($item['encoding_status']??'')==='ready'&&$videoUrl!==''
            ?((bool)($this->config['vod']['secure_media']??false)?'/admin/media/replays/'.$id:(filter_var($videoUrl,FILTER_VALIDATE_URL)?$videoUrl:rtrim($siteUrl,'/').'/'.ltrim($videoUrl,'/'))):null;
        Response::view('admin/replays/edit',compact('item','errors','playlists','selectedPlaylists','thumbnailUrl','videoPreviewUrl','siteUrl'),$httpStatus);
    }
    public function update(int $id):never {
        Permission::enforce('replays.manage');Csrf::enforce();$tenant=Permission::tenantId();
        $s=$this->db->prepare('SELECT * FROM replays WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);$old=$s->fetch(PDO::FETCH_ASSOC);
        if(!$old)Response::view('errors/404',[],404);
        $title=trim((string)($_POST['title']??''));$description=trim((string)($_POST['description']??''));
        $presenter=trim((string)($_POST['presenter']??''));$status=(string)($_POST['status']??$old['status']);$errors=[];
        if(mb_strlen($title)<2||mb_strlen($title)>190)$errors['title']='Saisissez un titre de 2 à 190 caractères.';
        if(mb_strlen($description)>10000)$errors['description']='La description est trop longue (10 000 caractères maximum).';
        if(mb_strlen($presenter)>190)$errors['presenter']='Le nom est trop long (190 caractères maximum).';
        if(!in_array($status,['draft','scheduled','published','unpublished'],true)&&$status!==$old['status'])$errors['status']='Statut invalide.';
        if(($old['encoding_status']??'')!=='ready'&&$status!==$old['status'])$errors['status']='Le statut ne peut pas changer pendant la préparation de la vidéo.';
        if($status==='published'&&$old['status']!=='published'&&(($old['encoding_status']??'')!=='ready'||empty($old['video_url'])||empty($old['media_verified_at'])||empty($old['rights_confirmed_at'])))$errors['status']='Le fichier et ses droits doivent être vérifiés avant publication.';
        $published=$this->dateField('published_at',$errors);$expires=$this->dateField('available_until',$errors);
        if($status==='scheduled'&&$published===null)$errors['published_at']='Indiquez une date de publication pour programmer la vidéo.';
        if($published!==null&&$expires!==null&&$expires<=$published)$errors['available_until']='La fin de disponibilité doit suivre la publication.';
        $ids=$_POST['playlist_ids']??[];
        if(!is_array($ids)||count($ids)>100)$errors['playlist_ids']='Sélection de playlists invalide.';
        if(is_array($ids))foreach($ids as $value){if(!is_string($value)||!ctype_digit($value)){$errors['playlist_ids']='Sélection de playlists invalide.';break;}}
        $ids=is_array($ids)?array_values(array_unique(array_map('intval',$ids))):[];
        if($ids&&min($ids)<1)$errors['playlist_ids']='Sélection de playlists invalide.';
        if($ids){$known=$this->db->prepare('SELECT id FROM smartdtm_vod_playlists WHERE tenant_id=:tenant');$known->execute(['tenant'=>$tenant]);$allowed=array_map('intval',$known->fetchAll(PDO::FETCH_COLUMN));if(array_diff($ids,$allowed))$errors['playlist_ids']='Une playlist n’appartient pas à cette église.';}
        $input=['title'=>$title,'description'=>$description,'presenter'=>$presenter,'status'=>$status,
            'published_at'=>(string)($_POST['published_at']??''),'available_until'=>(string)($_POST['available_until']??''),'playlist_ids'=>$ids];
        $thumbnailPath=null;$thumbnail=(string)($old['thumbnail']??'');
        if(isset($_FILES['thumbnail_file'])&&($_FILES['thumbnail_file']['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_NO_FILE){
            try{$public=(string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public');
                $relative=$this->upload->image($_FILES['thumbnail_file'],$tenant,$public.'/uploads/replays/thumbnails',(int)($this->config['upload']['image_mb']??5));
                $thumbnail='/uploads/replays/thumbnails/'.$relative;$thumbnailPath=$public.$thumbnail;
            }catch(\Throwable){$errors['thumbnail_file']='Image invalide ou transfert impossible. Utilisez un JPG, PNG ou WebP autorisé.';}
        }elseif(($_POST['remove_thumbnail']??null)==='1'){$thumbnail='';}
        if($errors){$this->discardUploadedFile((string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'),$thumbnailPath);$this->edit($id,$input,$errors,422);}
        try{
            $this->db->beginTransaction();
            $u=$this->db->prepare('UPDATE replays SET presenter=:presenter,status=:status,requested_status=:status_requested,published_at=:published,available_until=:expires,thumbnail=:thumbnail,updated_by=:user WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL');
            $requestedStatus=in_array($status,['draft','scheduled','published','unpublished'],true)?$status:($old['requested_status']??null);
            $u->execute(['presenter'=>$presenter?:null,'status'=>$status,'status_requested'=>$requestedStatus,'published'=>$published,'expires'=>$expires,'thumbnail'=>$thumbnail?:null,'user'=>(int)($_SESSION['user']['id']??0),'id'=>$id,'tenant'=>$tenant]);
            $language=(string)($old['original_language']?:'fr');
            $t=$this->db->prepare('SELECT id FROM replay_translations WHERE replay_id=:id AND language_code=:language LIMIT 1');$t->execute(['id'=>$id,'language'=>$language]);$translationId=$t->fetchColumn();
            if($translationId){$t=$this->db->prepare('UPDATE replay_translations SET title=:title,short_description=:description,full_description=:full WHERE id=:id');$t->execute(['title'=>$title,'description'=>$description,'full'=>$description,'id'=>$translationId]);}
            else{$t=$this->db->prepare('INSERT INTO replay_translations(replay_id,language_code,title,short_description,full_description) VALUES(:id,:language,:title,:description,:full)');$t->execute(['id'=>$id,'language'=>$language,'title'=>$title,'description'=>$description,'full'=>$description]);}
            $current=$this->db->prepare('SELECT playlist_id FROM smartdtm_vod_playlist_items WHERE tenant_id=:tenant AND replay_id=:id');$current->execute(['tenant'=>$tenant,'id'=>$id]);$currentIds=array_map('intval',$current->fetchAll(PDO::FETCH_COLUMN));
            $remove=$this->db->prepare('DELETE FROM smartdtm_vod_playlist_items WHERE tenant_id=:tenant AND replay_id=:replay AND playlist_id=:playlist');
            foreach(array_diff($currentIds,$ids) as $playlist)$remove->execute(['tenant'=>$tenant,'replay'=>$id,'playlist'=>$playlist]);
            $next=$this->db->prepare('SELECT COALESCE(MAX(display_order),-1)+1 FROM smartdtm_vod_playlist_items WHERE tenant_id=:tenant AND playlist_id=:playlist');
            $add=$this->db->prepare('INSERT INTO smartdtm_vod_playlist_items(playlist_id,tenant_id,replay_id,display_order) VALUES(:playlist,:tenant,:replay,:position)');
            foreach(array_diff($ids,$currentIds) as $playlist){$next->execute(['tenant'=>$tenant,'playlist'=>$playlist]);$add->execute(['playlist'=>$playlist,'tenant'=>$tenant,'replay'=>$id,'position'=>(int)$next->fetchColumn()]);}
            $this->audit->record($tenant,'update','replays',$id,['status'=>$old['status'],'thumbnail'=>$old['thumbnail']],['status'=>$status,'title'=>$title,'thumbnail'=>$thumbnail,'playlist_ids'=>$ids]);
            $this->db->commit();
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();$this->discardUploadedFile((string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'),$thumbnailPath);throw $e;}
        Flash::set('success','Vidéo mise à jour.');header('Location: /admin/replays/'.$id.'/preview',true,303);exit;
    }
    public function create(array $item=[],array $errors=[],int $httpStatus=200):never {Permission::enforce('replays.manage');$tenant=Permission::tenantId();Response::view('admin/replays/form',['item'=>$item,'errors'=>$errors,'playlists'=>$this->vodPlaylists($tenant),'limits'=>$this->limits()],$httpStatus);}
    public function store():never {Permission::enforce('replays.manage');if(UploadService::postMaxExceeded())$this->create([],['video_file'=>'La requête dépasse post_max_size du serveur PHP.'],413);Csrf::enforce();$tenant=Permission::tenantId();$title=trim((string)($_POST['title']??''));$slug=trim((string)($_POST['slug']??''));$language=(string)($_POST['original_language']??'fr');$videoUrl=trim((string)($_POST['video_url']??''));$errors=[];
        if($title==='')$errors['title']='Le titre est obligatoire.';if($slug==='')$slug='video-'.bin2hex(random_bytes(8));if(!preg_match('/^[a-z0-9-]+$/',$slug))$errors['slug']='Utilisez des minuscules, chiffres et tirets.';if(!in_array($language,['fr','en','ru'],true))$errors['original_language']='Langue invalide.';
        $originalKey=null;$originalPath=null;$originalBytes=null;$originalFormat=null;$uploadErrorCode=null;$direct=(bool)($this->config['vod']['direct_mp4']??true);$directMedia=null;
        try{if(isset($_FILES['video_file'])&&($_FILES['video_file']['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_NO_FILE){
            if($videoUrl!=='')$errors['video_url']='Choisissez un fichier ou une URL, pas les deux.';
            $root=(string)($this->config['vod']['private_root']??dirname(__DIR__,3).'/storage/private/video-intake');
            VideoStoragePaths::assertSafe($root,(string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'));
            $originalKey=$direct?$this->upload->sourceMp4($_FILES['video_file'],$tenant,$root,(int)($this->config['upload']['video_mb']??50)):$this->upload->sourceVideo($_FILES['video_file'],$tenant,$root,(int)($this->config['upload']['video_mb']??50));
            $originalPath=rtrim($root,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$originalKey);
            $originalPath=VideoStoragePaths::existingFile($root,$originalPath);
            $originalBytes=filesize($originalPath);
            if($originalBytes===false||$originalBytes<1||!is_readable($originalPath)||$originalBytes!==(int)($_FILES['video_file']['size']??0))throw new \RuntimeException('UPLOAD_INTEGRITY_FAILED');
            $originalFormat=strtolower(pathinfo($originalKey,PATHINFO_EXTENSION));
            $videoUrl='';
        }}catch(\Throwable $e){$uploadErrorCode=$e->getMessage();error_log('SmartDTM replay upload: '.get_debug_type($e).' '.$uploadErrorCode);$errors['video_file']=$this->uploadMessage($uploadErrorCode);}
        try {
        $policy=new HostedMediaPolicy((string)($this->config['vod']['site_url']??'https://live.fermekilo6.com'),(string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'));
        $videoType=$originalKey!==null?'mp4':$policy->type($videoUrl,$tenant);
        if($videoType===null)$errors['video_url']='Ajoutez un fichier original ou un MP4/HLS du site autorisé.';
        $thumbnail=trim((string)($_POST['thumbnail']??''));$uploadedThumbnailPath=null;
        try{if(isset($_FILES['thumbnail_file'])&&($_FILES['thumbnail_file']['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_NO_FILE){$relative=$this->upload->image($_FILES['thumbnail_file'],$tenant,(string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public').'/uploads/replays/thumbnails',(int)($this->config['upload']['image_mb']??5));$thumbnail='/uploads/replays/thumbnails/'.$relative;$uploadedThumbnailPath=(string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public').$thumbnail;}}catch(\Throwable $e){error_log('SmartDTM replay thumbnail upload: '.get_debug_type($e).' '.$e->getMessage());$errors['thumbnail_file']='Miniature invalide.';}
        $status=(string)($_POST['status']??($originalKey!==null?'published':'draft'));if(!in_array($status,['draft','scheduled','published','unpublished'],true))$status='draft';$requestedStatus=$originalKey!==null?$status:null;if($originalKey!==null&&!$direct)$status='processing';
        $published=$this->dateField('published_at',$errors);
        $expires=$this->dateField('available_until',$errors);
        if($published!==null&&$expires!==null&&$expires<=$published)$errors['available_until']='La date de fin doit suivre la publication.';
        $verified=$originalKey===null&&$videoType!==null&&$policy->verified($videoUrl,$tenant);
        $rights=isset($_POST['rights_confirmed'])&&$_POST['rights_confirmed']==='1';
        $download=isset($_POST['download_allowed'])&&$_POST['download_allowed']==='1';
        if($status==='published'&&$originalKey===null&&!$verified)$errors['video_url']='Le fichier doit répondre avant publication (MP4/HLS et type MIME correct).';
        if(($status==='published'||$originalKey!==null)&&!$rights)$errors['rights_confirmed']='Confirmez les droits du fichier original.';
        if($download&&(!$rights||$originalKey===null))$errors['download_allowed']='Le téléchargement nécessite un fichier original téléversé et vérifié.';
        if($download&&($_POST['download_rights_confirmed']??null)!=='1')$errors['download_rights_confirmed']='Confirmez les droits de téléchargement du fichier.';
        $playlistId=max(0,(int)($_POST['playlist_id']??0));
        if($playlistId>0&&!$this->vodPlaylistExists($tenant,$playlistId))$errors['playlist_id']='Playlist indisponible.';
        $channelId=max(0,(int)($_POST['channel_id']??0));
        if($channelId>0){$channel=$this->db->prepare('SELECT 1 FROM channels WHERE tenant_id=:tenant AND id=:id');$channel->execute(['tenant'=>$tenant,'id'=>$channelId]);if(!$channel->fetchColumn())$errors['channel_id']='Chaîne indisponible.';}
        $programId=($_POST['program_id']??'')!==''?(int)$_POST['program_id']:null;
        $categoryId=($_POST['category_id']??'')!==''?(int)$_POST['category_id']:null;
        if($programId!==null&&!$this->belongsToTenant('programs',$tenant,$programId))$errors['program_id']='Programme indisponible.';
        if($categoryId!==null&&!$this->belongsToTenant('categories',$tenant,$categoryId))$errors['category_id']='Catégorie indisponible.';
        if(!$errors&&$direct&&$originalKey!==null){try{$directMedia=$this->directPublisher()->publish($tenant,$originalKey,$originalBytes);$videoUrl=$directMedia['url'];$verified=true;}catch(\Throwable $e){error_log('SmartDTM direct MP4: '.get_debug_type($e).' '.$e->getMessage());$errors['video_file']=$this->directMessage($e->getMessage());}}
        if($errors){$this->discardUploadedFile($root??null,$originalPath);$this->discardUploadedFile((string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'),$uploadedThumbnailPath);$this->create($_POST+['video_url'=>$videoUrl,'thumbnail'=>$thumbnail],$errors,in_array($uploadErrorCode,['UPLOAD_PHP_LIMIT','UPLOAD_TOO_LARGE'],true)?413:422);}
        }catch(\Throwable $e){$this->discardUploadedFile($root??null,$originalPath);$this->discardUploadedFile((string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'),$uploadedThumbnailPath??null);throw $e;}
        try{$this->db->beginTransaction();$s=$this->db->prepare('INSERT INTO replays(tenant_id,channel_id,program_id,category_id,slug,video_type,video_url,thumbnail,duration_seconds,published_at,available_until,status,original_language,created_by,media_verified_at,rights_confirmed_at,download_allowed,original_storage_key,original_format,original_file_bytes,requested_status,encoding_status,output_file_bytes,output_sha256,media_version,encoded_at) VALUES(:tenant,:channel,:program,:category,:slug,:type,:url,:thumbnail,:duration,:published,:expires,:status,:language,:user,:verified,:rights,:download,:source,:format,:source_bytes,:requested,:encoding,:output_bytes,:output_sha,:version,:encoded)');$s->execute(['tenant'=>$tenant,'channel'=>$channelId?:null,'program'=>$programId,'category'=>$categoryId,'slug'=>$slug,'type'=>$videoType,'url'=>$originalKey!==null&&!$direct?null:$videoUrl,'thumbnail'=>$thumbnail?:null,'duration'=>max(0,(int)($_POST['duration_seconds']??0)),'published'=>$published?:gmdate('Y-m-d H:i:s'),'expires'=>$expires,'status'=>$status,'language'=>$language,'user'=>(int)($_SESSION['user']['id']??0),'verified'=>$verified?gmdate('Y-m-d H:i:s'):null,'rights'=>$rights?gmdate('Y-m-d H:i:s'):null,'download'=>$download?1:0,'source'=>$originalKey,'format'=>$originalFormat,'source_bytes'=>$originalBytes,'requested'=>$requestedStatus,'encoding'=>$originalKey!==null&&!$direct?'pending':'ready','output_bytes'=>$directMedia['bytes']??null,'output_sha'=>$directMedia['sha256']??null,'version'=>$directMedia!==null?bin2hex(random_bytes(16)):null,'encoded'=>$directMedia!==null?gmdate('Y-m-d H:i:s'):null]);$id=(int)$this->db->lastInsertId();if($originalKey!==null&&!$direct)$this->db->prepare("UPDATE replays SET encoding_queued_at=UTC_TIMESTAMP() WHERE id=:id AND tenant_id=:tenant")->execute(["id"=>$id,"tenant"=>$tenant]);$t=$this->db->prepare('INSERT INTO replay_translations(replay_id,language_code,title,short_description,full_description) VALUES(:id,:language,:title,:short,:full)');$description=trim((string)($_POST['description']??''));$t->execute(['id'=>$id,'language'=>$language,'title'=>$title,'short'=>$description,'full'=>$description]);if($playlistId>0){$link=$this->db->prepare('INSERT INTO smartdtm_vod_playlist_items(playlist_id,tenant_id,replay_id,display_order) VALUES(:playlist,:tenant,:replay,0)');$link->execute(['playlist'=>$playlistId,'tenant'=>$tenant,'replay'=>$id]);}if($originalPath!==null){$confirmed=VideoStoragePaths::existingFile($root,$originalPath);if(!is_readable($confirmed)||filesize($confirmed)!==$originalBytes)throw new \RuntimeException('UPLOAD_INTEGRITY_FAILED');}$this->db->commit();}catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();if($directMedia!==null){$outputRoot=(string)(($this->config['vod']['secure_media']??false)?$this->config['vod']['protected_root']:$this->config['vod']['public_root']);$this->discardUploadedFile($outputRoot,rtrim($outputRoot,'/\\').str_replace('/',DIRECTORY_SEPARATOR,(string)$directMedia['url']));}$this->discardUploadedFile($root??null,$originalPath);$this->discardUploadedFile((string)($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'),$uploadedThumbnailPath);throw $e;}
        try{$this->audit->record($tenant,'create','replays',$id,[],['slug'=>$slug,'status'=>$status,'video_type'=>$videoType]);}catch(\Throwable $e){error_log('SmartDTM replay audit failed: '.get_debug_type($e));}if($originalPath!==null)error_log('SmartDTM original stored replay_id='.$id.' php_tmp_dir='.dirname((string)($_FILES['video_file']['tmp_name']??'')).' path='.$originalPath.' bytes='.$originalBytes);Flash::set('success',$directMedia!==null?($status==='published'?'Votre vidéo a été publiée avec succès.':'Vidéo enregistrée et prête.'):($originalKey!==null?'Fichier enregistré sur le serveur. Préparation de la vidéo en cours.':'Rediffusion enregistrée avec succès.'));header('Location: /admin/replays/'.$id.'/preview',true,303);exit;}
    public function preview(int $id):never {
        Permission::enforce('replays.manage');
        $s=$this->db->prepare('SELECT r.*,c.name channel_name,COALESCE(t.title,r.slug) title,COALESCE(t.full_description,t.short_description,"") description FROM replays r LEFT JOIN channels c ON c.id=r.channel_id LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code=r.original_language WHERE r.tenant_id=:tenant AND r.id=:id LIMIT 1');
        $s->execute(['tenant'=>Permission::tenantId(),'id'=>$id]);$replay=$s->fetch();
        if(!$replay)Response::view('errors/404',[],404);
        $publicRoot=(string)(($this->config['vod']['secure_media']??false)?$this->config['vod']['protected_root']:($this->config['vod']['public_root']??dirname(__DIR__,3).'/public'));
        $privateRoot=(string)($this->config['vod']['private_root']??dirname(__DIR__,3).'/storage/private/video-intake');
        $phpTmp=(string)ini_get('upload_tmp_dir')?:sys_get_temp_dir();
        $original=$this->originalDiagnostic($replay);
        $workerRun=$this->workerLastRun();
        $direct=(bool)($this->config['vod']['direct_mp4']??true);$secure=(bool)($this->config['vod']['secure_media']??false);
        $siteUrl=(string)($this->config['vod']['site_url']??'https://live.fermekilo6.com');
        $shareKey=(string)($this->config['vod']['share_key']??'');
        $shareConfigured=preg_match('/^[a-f0-9]{64}$/iD',$shareKey)===1;
        Response::view('admin/replays/preview',compact('replay','publicRoot','privateRoot','phpTmp','original','workerRun','direct','siteUrl','secure','shareConfigured'));
    }
    public function setDownloadPermission(int $id):never {
        Permission::enforce('replays.manage');Csrf::enforce();$tenant=Permission::tenantId();
        $allow=($_POST['allow_download']??null)==='1';
        if(!in_array($_POST['allow_download']??null,['0','1'],true))Response::view('errors/404',[],404);
        if($allow&&($_POST['download_rights_confirmed']??null)!=='1'){
            Flash::set('error','Confirmez les droits de téléchargement avant d’autoriser la vidéo.');
            header('Location: /admin/replays/'.$id.'/preview',true,303);exit;
        }
        $s=$this->db->prepare('SELECT id,tenant_id,status,video_type,video_url,encoding_status,rights_confirmed_at,media_verified_at,original_storage_key,original_file_bytes,download_allowed FROM replays WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);$row=$s->fetch(PDO::FETCH_ASSOC);
        if(!$row)Response::view('errors/404',[],404);
        if($allow){
            $original=$this->originalDiagnostic($row);
            $valid=$row['status']==='published'&&$row['video_type']==='mp4'&&$row['encoding_status']==='ready'
                &&!empty($row['rights_confirmed_at'])&&!empty($row['media_verified_at'])&&!empty($row['original_storage_key'])
                &&$original['state']==='present'&&(int)$original['bytes']===(int)$row['original_file_bytes'];
            if(!$valid){Flash::set('error','Téléchargement refusé : la vidéo publiée, les droits et le fichier original doivent être vérifiés.');header('Location: /admin/replays/'.$id.'/preview',true,303);exit;}
        }
        $this->db->beginTransaction();
        try{
            $update=$this->db->prepare('UPDATE replays SET download_allowed=:allowed WHERE id=:id AND tenant_id=:tenant AND deleted_at IS NULL');
            $update->execute(['allowed'=>$allow?1:0,'id'=>$id,'tenant'=>$tenant]);
            if((bool)$row['download_allowed']!==$allow)$this->audit->record($tenant,'download_permission','replays',$id,['download_allowed'=>(bool)$row['download_allowed']],['download_allowed'=>$allow]);
            $this->db->commit();
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
        Flash::set('success',$allow?'Téléchargement autorisé pour cette vidéo. Activez la distribution protégée avant de tester le téléchargement dans l’application.':'Téléchargement désactivé pour cette vidéo.');
        header('Location: /admin/replays/'.$id.'/preview',true,303);exit;
    }
    public function retry(int $id):never {
        Permission::enforce('replays.manage');Csrf::enforce();$tenant=Permission::tenantId();
        $s=$this->db->prepare('UPDATE replays SET encoding_status="pending",status="processing",encoding_error=NULL,media_verified_at=NULL,video_url=NULL,encoding_queued_at=UTC_TIMESTAMP(),encoding_started_at=NULL,encoding_finished_at=NULL WHERE id=:id AND tenant_id=:tenant AND encoding_status="failed" AND original_storage_key IS NOT NULL');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);
        if($s->rowCount()!==1)Response::view('errors/404',[],404);
        $this->audit->record($tenant,'retry','replays',$id);
        Flash::set('success','La vidéo est remise en attente de traitement.');
        header('Location: /admin/replays/'.$id.'/preview',true,303);exit;
    }
    public function finalizeDirect(int $id):never {
        Permission::enforce('replays.manage');Csrf::enforce();$tenant=Permission::tenantId();
        if(!(bool)($this->config['vod']['direct_mp4']??true))Response::view('errors/404',[],404);
        $s=$this->db->prepare('SELECT id,tenant_id,status,requested_status,encoding_status,rights_confirmed_at,original_storage_key,original_file_bytes FROM replays WHERE id=:id AND tenant_id=:tenant LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);$row=$s->fetch(PDO::FETCH_ASSOC);
        if(!$row)Response::view('errors/404',[],404);
        if($row['encoding_status']==='ready'){Flash::set('success','Cette vidéo est déjà prête.');header('Location: /admin/replays/'.$id.'/preview',true,303);exit;}
        if(!in_array($row['encoding_status'],['pending','failed'],true)||empty($row['original_storage_key']))Response::view('errors/404',[],404);
        if(empty($row['rights_confirmed_at'])){Flash::set('error','Les droits de diffusion doivent être confirmés avant la publication.');header('Location: /admin/replays/'.$id.'/preview',true,303);exit;}
        try {
            $media=$this->directPublisher()->publish($tenant,(string)$row['original_storage_key'],(int)$row['original_file_bytes']);
            $requested=(string)($row['requested_status']?:$row['status']);
            if(!in_array($requested,['published','scheduled','draft','unpublished'],true))$requested='draft';
            $s=$this->db->prepare("UPDATE replays SET video_type='mp4',video_url=:url,status=:status,requested_status=:requested,encoding_status='ready',encoding_error=NULL,media_verified_at=UTC_TIMESTAMP(),output_file_bytes=:bytes,output_sha256=:sha,media_version=:version,encoded_at=UTC_TIMESTAMP(),encoding_finished_at=UTC_TIMESTAMP() WHERE id=:id AND tenant_id=:tenant AND encoding_status IN ('pending','failed') AND rights_confirmed_at IS NOT NULL");
            $s->execute(['url'=>$media['url'],'status'=>$requested,'requested'=>$requested,'bytes'=>$media['bytes'],'sha'=>$media['sha256'],'version'=>bin2hex(random_bytes(16)),'id'=>$id,'tenant'=>$tenant]);
            if($s->rowCount()!==1)throw new \RuntimeException('MP4_STATE_CHANGED');
            $this->audit->record($tenant,'finalize_direct','replays',$id);
            Flash::set('success',$requested==='published'?'Votre vidéo a été publiée avec succès.':'Vidéo finalisée et prête.');
        }catch(\Throwable $e){error_log('SmartDTM direct MP4 finalize: '.get_debug_type($e).' '.$e->getMessage());Flash::set('error',$this->directMessage($e->getMessage()));}
        header('Location: /admin/replays/'.$id.'/preview',true,303);exit;
    }
    private function directPublisher():DirectMp4Publisher {
        $output=($this->config['vod']['secure_media']??false)?$this->config['vod']['protected_root']:$this->config['vod']['public_root'];
        return new DirectMp4Publisher((string)$this->config['vod']['private_root'],(string)$output);
    }
    private function directMessage(string $code):string {return match($code){
        'MP4_CODEC_UNSUPPORTED','MP4_CODEC_UNCONFIRMED'=>'Codec non confirmé. Préparez un MP4 H.264 avec audio AAC avant l’envoi.',
        'MP4_STRUCTURE_INVALID','MP4_NO_MEDIA_SAMPLES','MP4_NO_VIDEO'=>'Fichier MP4 incomplet ou structure vidéo non valide.',
        'MP4_SOURCE_KEY_INVALID','VIDEO_FILE_OUTSIDE_ROOT_OR_MISSING','MP4_UNREADABLE','MP4_SIZE_MISMATCH'=>'Original privé introuvable ou taille incorrecte.',
        'MP4_COPY_FAILED','MP4_PUBLISH_FAILED','MP4_INTEGRITY_FAILED','OUTPUT_DISK_FULL'=>'La copie publique n’a pas pu être vérifiée. Vérifiez le stockage du serveur.',
        'RIGHTS_NOT_CONFIRMED'=>'Confirmez les droits avant la publication.',
        default=>'La publication directe a échoué. Consultez les journaux privés du serveur.'};}
    private function options(string $table,int $tenant):array {$label=$table==='programs'?'COALESCE((SELECT title FROM program_translations WHERE program_id='.$table.'.id AND language_code="fr" LIMIT 1),"Programme")':'COALESCE(name,slug)';if($table==='categories')$label='slug';$s=$this->db->prepare("SELECT id,$label label FROM $table WHERE tenant_id=:tenant ORDER BY id DESC LIMIT 200");$s->execute(['tenant'=>$tenant]);return $s->fetchAll();}
    private function vodPlaylists(int $tenant):array {$s=$this->db->prepare('SELECT id,title FROM smartdtm_vod_playlists WHERE tenant_id=:tenant AND status="published" ORDER BY display_order,id');$s->execute(['tenant'=>$tenant]);return $s->fetchAll();}
    private function vodPlaylistExists(int $tenant,int $id):bool {$s=$this->db->prepare('SELECT 1 FROM smartdtm_vod_playlists WHERE tenant_id=:tenant AND id=:id AND status="published"');$s->execute(['tenant'=>$tenant,'id'=>$id]);return (bool)$s->fetchColumn();}
    private function belongsToTenant(string $table,int $tenant,int $id):bool {
        if(!in_array($table,['programs','categories'],true)||$id<1)return false;
        $s=$this->db->prepare("SELECT 1 FROM $table WHERE tenant_id=:tenant AND id=:id");
        $s->execute(['tenant'=>$tenant,'id'=>$id]);return (bool)$s->fetchColumn();
    }
    private function dateField(string $field,array &$errors):?string {
        $raw=trim((string)($_POST[$field]??''));if($raw==='')return null;
        $date=\DateTimeImmutable::createFromFormat('!Y-m-d\TH:i',$raw);
        if(!$date||$date->format('Y-m-d\TH:i')!==$raw){$errors[$field]='Date invalide.';return null;}
        return $date->format('Y-m-d H:i:s');
    }
    private function limits():array {return ['application'=>(int)($this->config['upload']['video_mb']??50),'php_upload'=>ini_get('upload_max_filesize'),'php_post'=>ini_get('post_max_size'),'execution'=>ini_get('max_execution_time')];}
    private function originalDiagnostic(array $replay):array {
        $key=(string)($replay['original_storage_key']??'');$tenant=(int)($replay['tenant_id']??0);
        if($key==='')return ['state'=>'none','bytes'=>null];
        if($tenant<1||!preg_match('#^'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.(mp4|mov|mkv|avi|webm)$#D',$key))return ['state'=>'invalid','bytes'=>null];
        $root=(string)($this->config['vod']['private_root']??dirname(__DIR__,3).'/storage/private/video-intake');
        $path=rtrim($root,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$key);
        try{$path=VideoStoragePaths::existingFile($root,$path);}catch(\Throwable){return ['state'=>'missing','bytes'=>null];}
        if(!is_readable($path))return ['state'=>'unreadable','bytes'=>null];
        $bytes=filesize($path);
        return $bytes!==false&&$bytes>0?['state'=>'present','bytes'=>$bytes]:['state'=>'empty','bytes'=>$bytes===false?null:$bytes];
    }
    private function workerLastRun():?array {
        $root=(string)($this->config['vod']['private_root']??dirname(__DIR__,3).'/storage/private/video-intake');
        try{$path=VideoStoragePaths::existingFile($root,rtrim($root,'/\\').DIRECTORY_SEPARATOR.'.video-worker-last-run');}
        catch(\Throwable){return null;}
        if(!is_readable($path))return null;
        $line=trim((string)file_get_contents($path,false,null,0,100));
        return preg_match('/^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z) (started|processed|busy|empty|failed)$/D',$line,$m)?['at'=>$m[1],'state'=>$m[2]]:null;
    }
    private function discardUploadedFile(?string $root,?string $path):void {
        if($root===null||$path===null)return;
        try{$safe=VideoStoragePaths::existingFile($root,$path);if(!unlink($safe))error_log('SmartDTM upload cleanup failed');}
        catch(\Throwable $e){error_log('SmartDTM upload cleanup: '.get_debug_type($e));}
    }
    private function uploadMessage(string $code):string {return match($code){
        'UPLOAD_PHP_LIMIT'=>'Le fichier dépasse upload_max_filesize ou MAX_FILE_SIZE du serveur PHP.',
        'UPLOAD_TOO_LARGE'=>'Le fichier dépasse la limite autorisée.',
        'UPLOAD_PARTIAL'=>'Le fichier n’a été reçu que partiellement. Réessayez.',
        'UPLOAD_NO_FILE'=>'Aucun fichier vidéo reçu.',
        'UPLOAD_TMP_DIRECTORY_MISSING','UPLOAD_TMP_WRITE_FAILED','UPLOAD_TMP_INVALID'=>'Le stockage temporaire PHP est indisponible.',
        'UPLOAD_EXTENSION_BLOCKED','UPLOAD_DISABLED'=>'Le serveur PHP bloque les téléversements.',
        'UPLOAD_TYPE_INVALID','UPLOAD_EXTENSION_INVALID'=>'Format vidéo non accepté.',
        'UPLOAD_DISK_FULL'=>'Espace disque insuffisant.',
        'UPLOAD_DIRECTORY_CREATE_FAILED','VIDEO_ROOT_CREATE_FAILED','VIDEO_ROOT_UNAVAILABLE','VIDEO_DIRECTORY_CREATE_FAILED','VIDEO_DIRECTORY_NOT_WRITABLE','UPLOAD_PERMISSIONS_FAILED'=>'Dossier ou fichier de stockage indisponible ou non accessible en écriture.',
        'UPLOAD_MOVE_FAILED','UPLOAD_INTEGRITY_FAILED'=>'Le transfert ou la vérification du fichier a échoué. Réessayez ou contactez l’administrateur.',
        default=>'Le téléversement a échoué.'};}
}
