<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;
use Chbp\Middleware\Permission;
use Chbp\Repositories\VodPlaylistRepository;
use Chbp\Security\Csrf;
use Chbp\Support\Response;
use PDO;

final class VodPlaylistController {
    public function __construct(private PDO $db) {}

    public function index():never {
        Permission::enforce('replays.manage');
        header('Cache-Control: no-store, private');
        $tenant=Permission::tenantId();$repo=new VodPlaylistRepository($this->db);
        $editing=max(0,(int)($_GET['edit']??0));
        $item=$editing>0?$repo->adminFind($tenant,$editing):null;
        if($editing>0&&$item===null)Response::view('errors/404',[],404);
        Response::view('admin/replays/playlists',[
            'playlists'=>$repo->adminList($tenant),'item'=>$item,
            'selected'=>$item?$repo->adminItems($tenant,$editing):[],
        ]);
    }

    public function show(int $id):never {
        Permission::enforce('replays.manage');
        header('Cache-Control: no-store, private');
        $tenant=Permission::tenantId();$repo=new VodPlaylistRepository($this->db);
        $playlist=$repo->adminFind($tenant,$id);
        if($playlist===null)Response::view('errors/404',[],404);
        $items=$repo->adminItems($tenant,$id);
        $associated=array_fill_keys(array_map(static fn(array $item):int=>(int)$item['replay_id'],$items),true);
        $available=array_values(array_filter($repo->videoOptions($tenant),static fn(array $video):bool=>!isset($associated[(int)$video['id']])));
        Response::view('admin/replays/playlist_detail',compact('playlist','items','available'));
    }

    public function save():never {
        Permission::enforce('replays.manage');Csrf::enforce();
        header('Cache-Control: no-store, private');
        $tenant=Permission::tenantId();$repo=new VodPlaylistRepository($this->db);
        $id=max(0,(int)($_POST['id']??0));
        $title=trim((string)($_POST['title']??''));$description=trim((string)($_POST['description']??''));
        $thumbnail=trim((string)($_POST['thumbnail']??''));$status=(string)($_POST['status']??'draft');
        $ids=is_array($_POST['replay_ids']??null)?$_POST['replay_ids']:[];
        if(mb_strlen($title)<3||mb_strlen($title)>190||mb_strlen($description)>2000||!in_array($status,['draft','published','disabled'],true)||count($ids)>100)Response::error('VALIDATION_ERROR','Playlist invalide.',422);
        if($thumbnail!==''&&(!filter_var($thumbnail,FILTER_VALIDATE_URL)||parse_url($thumbnail,PHP_URL_SCHEME)!=='https'))Response::error('VALIDATION_ERROR','Miniature invalide.',422);
        $selected=[];foreach($ids as $value){if(!is_scalar($value)||!ctype_digit((string)$value)||intVal($value)<1)Response::error('VALIDATION_ERROR','Vidéo invalide.',422);$selected[]=(int)$value;}
        if(count($selected)!==count(array_unique($selected)))Response::error('VALIDATION_ERROR','Doublon de vidéo.',422);
        $order=is_array($_POST['replay_order']??null)?$_POST['replay_order']:[];
        $positions=[];foreach($selected as $replay){$value=$order[$replay]??0;if(!is_scalar($value)||!ctype_digit((string)$value)||(int)$value>9999)Response::error('VALIDATION_ERROR','Ordre invalide.',422);$positions[$replay]=(int)$value;}
        usort($selected,static fn(int $a,int $b):int=>($positions[$a]<=>$positions[$b])?:($a<=>$b));
        try{$id=$repo->save($tenant,$id?:null,['title'=>$title,'description'=>$description?:null,'thumbnail'=>$thumbnail?:null,'status'=>$status,'display_order'=>max(-999,min(999,(int)($_POST['display_order']??0)))],$selected);}catch(\InvalidArgumentException|\OutOfBoundsException){Response::error('VALIDATION_ERROR','Vidéo ou playlist indisponible.',422);}
        header('Location: /admin/vod-playlists/'.(int)$id,true,303);exit;
    }

    public function addVideo(int $id):never {
        Permission::enforce('replays.manage');Csrf::enforce();
        $tenant=Permission::tenantId();$replay=filter_input(INPUT_POST,'replay_id',FILTER_VALIDATE_INT,['options'=>['min_range'=>1]]);
        if($replay===false||$replay===null||!(new VodPlaylistRepository($this->db))->addVideo($tenant,$id,$replay))Response::error('VALIDATION_ERROR','Vidéo ou playlist indisponible.',422);
        header('Location: /admin/vod-playlists/'.$id,true,303);exit;
    }

    public function removeVideo(int $id,int $replay):never {
        Permission::enforce('replays.manage');Csrf::enforce();
        if(!(new VodPlaylistRepository($this->db))->removeVideo(Permission::tenantId(),$id,$replay))Response::view('errors/404',[],404);
        header('Location: /admin/vod-playlists/'.$id,true,303);exit;
    }

    public function moveVideo(int $id,int $replay):never {
        Permission::enforce('replays.manage');Csrf::enforce();
        $direction=(string)($_POST['direction']??'');
        if(!(new VodPlaylistRepository($this->db))->moveVideo(Permission::tenantId(),$id,$replay,$direction))Response::error('VALIDATION_ERROR','Déplacement indisponible.',422);
        header('Location: /admin/vod-playlists/'.$id,true,303);exit;
    }
}
