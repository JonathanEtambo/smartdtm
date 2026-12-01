<?php
declare(strict_types=1);
namespace Chbp\Services;

use PDO;

final class ThoughtsService {
    public function __construct(private PDO $db) {}

    public function active(int $tenant): array {
        $s=$this->db->prepare('SELECT a.id,a.title,a.description,a.content_type,a.scripture_reference,a.image_url,a.starts_at,a.ends_at,m.display_name author_name,m.photo_url author_photo_url FROM announcements a JOIN smartdtm_members m ON m.id=a.author_member_id AND m.tenant_id=a.tenant_id WHERE a.tenant_id=:tenant AND a.content_type IN ("thought_day","thought_week") AND a.status="published" AND a.author_public_consent=1 AND a.starts_at<=UTC_TIMESTAMP() AND a.ends_at>UTC_TIMESTAMP() ORDER BY FIELD(a.content_type,"thought_day","thought_week"),a.starts_at DESC,a.id DESC LIMIT 24');
        $s->execute(['tenant'=>$tenant]);return $s->fetchAll(PDO::FETCH_ASSOC);
    }

    public function mine(int $tenant,int $member): array {
        $s=$this->db->prepare('SELECT id,title,description,content_type,scripture_reference,image_url,starts_at,ends_at,status,author_public_consent FROM announcements WHERE tenant_id=:tenant AND author_member_id=:member AND content_type IN ("thought_day","thought_week") ORDER BY id DESC LIMIT 100');
        $s->execute(['tenant'=>$tenant,'member'=>$member]);return $s->fetchAll(PDO::FETCH_ASSOC);
    }

    public function mayPublish(int $tenant,int $member): bool {
        $s=$this->db->prepare('SELECT thoughts_publish_enabled FROM smartdtm_members WHERE id=:member AND tenant_id=:tenant AND status="active" AND thoughts_role IN ("pastor","leader") LIMIT 1');
        $s->execute(['member'=>$member,'tenant'=>$tenant]);return (int)$s->fetchColumn()===1;
    }

    public function save(int $tenant,int $member,?int $id,array $data): int {
        if(!$this->mayPublish($tenant,$member))throw new \DomainException('FORBIDDEN');
        if($id!==null){
            $s=$this->db->prepare('SELECT status FROM announcements WHERE id=:id AND tenant_id=:tenant AND author_member_id=:member AND content_type IN ("thought_day","thought_week") LIMIT 1');
            $s->execute(['id'=>$id,'tenant'=>$tenant,'member'=>$member]);$old=$s->fetchColumn();
            if($old===false)throw new \DomainException('FORBIDDEN');
            if($old!=='draft' && $data['status']==='draft')throw new \InvalidArgumentException('STATUS_INVALID');
            $s=$this->db->prepare('UPDATE announcements SET title=:title,description=:description,content_type=:type,scripture_reference=:scripture,image_url=:image,starts_at=:starts,ends_at=:ends,status=:status,author_public_consent=:consent WHERE id=:id AND tenant_id=:tenant AND author_member_id=:member');
            $s->execute([...$data,'id'=>$id,'tenant'=>$tenant,'member'=>$member]);return $id;
        }
        $s=$this->db->prepare('INSERT INTO announcements(tenant_id,title,description,category,image_url,starts_at,ends_at,status,content_type,author_member_id,scripture_reference,author_public_consent) VALUES(:tenant,:title,:description,"Pensée",:image,:starts,:ends,:status,:type,:member,:scripture,:consent)');
        $s->execute([...$data,'tenant'=>$tenant,'member'=>$member]);return (int)$this->db->lastInsertId();
    }

    public static function period(string $type,?\DateTimeImmutable $now=null): array {
        if(!in_array($type,['thought_day','thought_week'],true))throw new \InvalidArgumentException('TYPE_INVALID');
        $zone=new \DateTimeZone('Africa/Kinshasa');$now=($now??new \DateTimeImmutable('now',new \DateTimeZone('UTC')))->setTimezone($zone);
        $end=$type==='thought_day'?$now->setTime(0,0)->modify('+1 day'):$now->setTime(0,0)->modify('next monday');
        return [$now->setTimezone(new \DateTimeZone('UTC'))->format('Y-m-d H:i:s'),$end->setTimezone(new \DateTimeZone('UTC'))->format('Y-m-d H:i:s')];
    }
}
