<?php
declare(strict_types=1);
namespace Chbp\Repositories;
use PDO;

final class VodPlaylistRepository {
    public function __construct(private PDO $db) {}

    public function publicList(int $tenant):array {
        $s=$this->db->prepare('SELECT id,title,description,thumbnail,display_order FROM smartdtm_vod_playlists WHERE tenant_id=:tenant AND status="published" ORDER BY display_order,id LIMIT 30');
        $s->execute(['tenant'=>$tenant]);
        $catalogue=new ContentRepository($this->db);
        return array_map(function(array $playlist)use($tenant,$catalogue):array {
            $videos=$this->publicVideos($tenant,(int)$playlist['id'],$catalogue);
            $playlist['video_count']=count($videos);
            $playlist['preview']=array_slice($videos,0,3);
            return $playlist;
        },$s->fetchAll());
    }

    public function publicFind(int $tenant,int $id):?array {
        $s=$this->db->prepare('SELECT id,title,description,thumbnail,display_order FROM smartdtm_vod_playlists WHERE id=:id AND tenant_id=:tenant AND status="published" LIMIT 1');
        $s->execute(['id'=>$id,'tenant'=>$tenant]);
        return $s->fetch()?:null;
    }

    public function publicVideos(int $tenant,int $playlist,?ContentRepository $catalogue=null):array {
        $s=$this->db->prepare('SELECT i.replay_id FROM smartdtm_vod_playlists p JOIN smartdtm_vod_playlist_items i ON i.playlist_id=p.id AND i.tenant_id=p.tenant_id WHERE p.id=:playlist AND p.tenant_id=:tenant AND p.status="published" ORDER BY i.display_order,i.replay_id LIMIT 100');
        $s->execute(['playlist'=>$playlist,'tenant'=>$tenant]);
        $catalogue??=new ContentRepository($this->db);
        $items=[];
        foreach($s->fetchAll() as $row){$video=$catalogue->replay($tenant,(int)$row['replay_id']);if($video!==null)$items[]=$video;}
        return $items;
    }

    public function adminList(int $tenant):array {
        $s=$this->db->prepare('SELECT * FROM smartdtm_vod_playlists WHERE tenant_id=:tenant ORDER BY display_order,id LIMIT 100');$s->execute(['tenant'=>$tenant]);
        return array_map(function(array $playlist)use($tenant):array {
            $items=$this->adminItems($tenant,(int)$playlist['id']);
            $playlist['associated_count']=count($items);
            $playlist['readable_count']=count(array_filter($items,static fn(array $item):bool=>$item['readable']));
            return $playlist;
        },$s->fetchAll());
    }

    public function adminFind(int $tenant,int $id):?array {
        $s=$this->db->prepare('SELECT * FROM smartdtm_vod_playlists WHERE tenant_id=:tenant AND id=:id LIMIT 1');$s->execute(['tenant'=>$tenant,'id'=>$id]);return $s->fetch()?:null;
    }

    public function adminItems(int $tenant,int $playlist):array {
        $s=$this->db->prepare('SELECT i.replay_id,i.display_order,r.status,r.encoding_status,r.encoding_error,r.video_url,r.thumbnail,r.duration_seconds,COALESCE(t.title,r.slug) title FROM smartdtm_vod_playlist_items i JOIN replays r ON r.id=i.replay_id AND r.tenant_id=i.tenant_id LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code="fr" WHERE i.tenant_id=:tenant AND i.playlist_id=:playlist ORDER BY i.display_order,i.replay_id');
        $s->execute(['tenant'=>$tenant,'playlist'=>$playlist]);
        $catalogue=new ContentRepository($this->db);
        return array_map(function(array $item)use($tenant,$catalogue):array {
            $item['readable']=$catalogue->replay($tenant,(int)$item['replay_id'])!==null;
            $item['readiness_reason']=$item['readable']?'Prête':match(true){
                $item['encoding_status']==='pending'=>'En attente du traitement',
                $item['encoding_status']==='running'=>'Traitement en cours',
                $item['encoding_status']==='failed'=>'Échec du traitement',
                $item['status']!=='published'=>'Non publiée',
                empty($item['video_url'])=>'URL de lecture absente',
                default=>'Média indisponible ou non vérifié',
            };
            return $item;
        },$s->fetchAll());
    }

    public function videoOptions(int $tenant):array {
        $s=$this->db->prepare('SELECT r.id,r.slug,r.status,r.encoding_status,COALESCE(t.title,r.slug) title FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code="fr" WHERE r.tenant_id=:tenant AND r.deleted_at IS NULL ORDER BY r.published_at DESC,r.id DESC LIMIT 200');$s->execute(['tenant'=>$tenant]);return $s->fetchAll();
    }

    public function addVideo(int $tenant,int $playlist,int $replay):bool {
        $this->db->beginTransaction();
        try {
            if($this->adminFind($tenant,$playlist)===null){$this->db->rollBack();return false;}
            $video=$this->db->prepare('SELECT 1 FROM replays WHERE id=:replay AND tenant_id=:tenant AND deleted_at IS NULL');
            $video->execute(['replay'=>$replay,'tenant'=>$tenant]);
            if(!$video->fetchColumn()){$this->db->rollBack();return false;}
            $exists=$this->db->prepare('SELECT 1 FROM smartdtm_vod_playlist_items WHERE playlist_id=:playlist AND tenant_id=:tenant AND replay_id=:replay');
            $exists->execute(['playlist'=>$playlist,'tenant'=>$tenant,'replay'=>$replay]);
            if($exists->fetchColumn()){$this->db->rollBack();return false;}
            $order=$this->db->prepare('SELECT COALESCE(MAX(display_order),-1)+1 FROM smartdtm_vod_playlist_items WHERE playlist_id=:playlist AND tenant_id=:tenant');
            $order->execute(['playlist'=>$playlist,'tenant'=>$tenant]);
            $insert=$this->db->prepare('INSERT INTO smartdtm_vod_playlist_items(playlist_id,tenant_id,replay_id,display_order) VALUES(:playlist,:tenant,:replay,:position)');
            $insert->execute(['playlist'=>$playlist,'tenant'=>$tenant,'replay'=>$replay,'position'=>(int)$order->fetchColumn()]);
            $this->db->commit();return true;
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }

    public function removeVideo(int $tenant,int $playlist,int $replay):bool {
        $s=$this->db->prepare('DELETE FROM smartdtm_vod_playlist_items WHERE playlist_id=:playlist AND tenant_id=:tenant AND replay_id=:replay');
        $s->execute(['playlist'=>$playlist,'tenant'=>$tenant,'replay'=>$replay]);
        return $s->rowCount()===1;
    }

    public function moveVideo(int $tenant,int $playlist,int $replay,string $direction):bool {
        if(!in_array($direction,['up','down'],true))return false;
        $this->db->beginTransaction();
        try {
            if($this->adminFind($tenant,$playlist)===null){$this->db->rollBack();return false;}
            $s=$this->db->prepare('SELECT replay_id FROM smartdtm_vod_playlist_items WHERE playlist_id=:playlist AND tenant_id=:tenant ORDER BY display_order,replay_id');
            $s->execute(['playlist'=>$playlist,'tenant'=>$tenant]);$ids=array_map('intval',$s->fetchAll(PDO::FETCH_COLUMN));
            $index=array_search($replay,$ids,true);$next=$index===false?-1:$index+($direction==='up'?-1:1);
            if($index===false||$next<0||$next>=count($ids)){$this->db->rollBack();return false;}
            [$ids[$index],$ids[$next]]=[$ids[$next],$ids[$index]];
            $update=$this->db->prepare('UPDATE smartdtm_vod_playlist_items SET display_order=:position WHERE playlist_id=:playlist AND tenant_id=:tenant AND replay_id=:replay');
            foreach($ids as $position=>$id)$update->execute(['position'=>$position,'playlist'=>$playlist,'tenant'=>$tenant,'replay'=>$id]);
            $this->db->commit();return true;
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }

    public function save(int $tenant,?int $id,array $data,array $items):int {
        $this->db->beginTransaction();
        try{
            if($id===null){$s=$this->db->prepare('INSERT INTO smartdtm_vod_playlists(tenant_id,title,description,thumbnail,status,display_order) VALUES(:tenant,:title,:description,:thumbnail,:status,:display_order)');$s->execute(['tenant'=>$tenant]+$data);$id=(int)$this->db->lastInsertId();}
            else{$s=$this->db->prepare('UPDATE smartdtm_vod_playlists SET title=:title,description=:description,thumbnail=:thumbnail,status=:status,display_order=:display_order WHERE id=:id AND tenant_id=:tenant');$s->execute($data+['id'=>$id,'tenant'=>$tenant]);if(!$this->adminFind($tenant,$id))throw new \OutOfBoundsException('PLAYLIST_NOT_FOUND');}
            $del=$this->db->prepare('DELETE FROM smartdtm_vod_playlist_items WHERE playlist_id=:id AND tenant_id=:tenant');$del->execute(['id'=>$id,'tenant'=>$tenant]);
            $insert=$this->db->prepare('INSERT INTO smartdtm_vod_playlist_items(playlist_id,tenant_id,replay_id,display_order) SELECT :playlist,:tenant,r.id,:display_order FROM replays r WHERE r.id=:replay AND r.tenant_id=:replay_tenant AND r.deleted_at IS NULL');
            foreach($items as $position=>$replay){$insert->execute(['playlist'=>$id,'tenant'=>$tenant,'display_order'=>$position,'replay'=>$replay,'replay_tenant'=>$tenant]);if($insert->rowCount()!==1)throw new \InvalidArgumentException('VIDEO_NOT_PUBLISHED');}
            $this->db->commit();return $id;
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }
}
