<?php
declare(strict_types=1);
namespace Chbp\Services;

use PDO;
use PDOException;

/** Counts confirmed SmartDTM playback starts. A repeated event ID is idempotent. */
final class MediaViewService {
    public function __construct(private PDO $db) {}

    public function record(int $tenant,string $kind,int $id,string $eventId):int {
        if($tenant<1||$id<1||!in_array($kind,['replay','live'],true)||!preg_match('/^[a-f0-9]{32}$/D',$eventId))throw new \InvalidArgumentException('MEDIA_VIEW_INVALID');
        $table=$kind==='replay'?'replays':'youtube_videos';
        $this->db->beginTransaction();
        try{
            if($kind==='replay'){
                $s=$this->db->prepare('SELECT id,view_count FROM replays WHERE tenant_id=:tenant AND id=:id AND status="published" AND encoding_status="ready" AND media_verified_at IS NOT NULL AND rights_confirmed_at IS NOT NULL AND deleted_at IS NULL AND (published_at IS NULL OR published_at<=:now) AND (available_until IS NULL OR available_until>:until) LIMIT 1');
                $now=gmdate('Y-m-d H:i:s');$s->execute(['tenant'=>$tenant,'id'=>$id,'now'=>$now,'until'=>$now]);
            }else{
                $s=$this->db->prepare('SELECT v.id,v.smartdtm_view_count FROM youtube_videos v JOIN youtube_channels c ON c.id=v.channel_id WHERE v.id=:id AND c.church_id=:tenant AND c.is_active=1 AND v.broadcast_type="live" AND v.actual_end_at IS NULL AND v.last_checked_at>=:fresh LIMIT 1');
                $s->execute(['id'=>$id,'tenant'=>$tenant,'fresh'=>gmdate('Y-m-d H:i:s',time()-600)]);
            }
            $row=$s->fetch(PDO::FETCH_ASSOC);
            if(!$row)throw new \OutOfBoundsException('MEDIA_NOT_FOUND');
            try{
                $s=$this->db->prepare('INSERT INTO smartdtm_media_view_events(tenant_id,media_kind,media_id,event_id) VALUES(:tenant,:kind,:id,:event)');
                $s->execute(['tenant'=>$tenant,'kind'=>$kind,'id'=>$id,'event'=>$eventId]);
                $field=$kind==='replay'?'view_count':'smartdtm_view_count';
                $s=$this->db->prepare('UPDATE '.$table.' SET '.$field.'='.$field.'+1 WHERE id=:id');
                $s->execute(['id'=>$id]);
            }catch(PDOException $e){
                if(!in_array((string)$e->getCode(),['23000','19'],true))throw $e;
            }
            $field=$kind==='replay'?'view_count':'smartdtm_view_count';
            $s=$this->db->prepare('SELECT '.$field.' FROM '.$table.' WHERE id=:id');$s->execute(['id'=>$id]);
            $count=(int)$s->fetchColumn();
            $this->db->commit();
            return $count;
        }catch(\Throwable $e){$this->db->rollBack();throw $e;}
    }
}
