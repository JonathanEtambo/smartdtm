<?php
declare(strict_types=1);
namespace Chbp\Repositories;

use PDO;

final class ClientFeaturesRepository {
    public function __construct(private PDO $db) {}

    private function rows(string $sql, array $args = []): array {
        $s = $this->db->prepare($sql);
        $s->execute($args);
        return $s->fetchAll(PDO::FETCH_ASSOC);
    }

    private function run(string $sql, array $args): int {
        $s = $this->db->prepare($sql);
        $s->execute($args);
        return $s->rowCount();
    }

    public function announcements(int $tenant): array {
        return $this->rows('SELECT id,title,description,category,image_url,action_url,starts_at,ends_at FROM announcements WHERE tenant_id=? AND content_type="announcement" AND status="published" AND starts_at<=UTC_TIMESTAMP() AND (ends_at IS NULL OR ends_at>UTC_TIMESTAMP()) ORDER BY display_order ASC,starts_at DESC,id DESC LIMIT 12', [$tenant]);
    }

    public function playlists(int $tenant): array {
        return $this->rows('SELECT p.id,p.title,p.description,COUNT(v.id) video_count,MIN(v.thumbnail_url) thumbnail_url FROM video_playlists p LEFT JOIN video_playlist_items i ON i.playlist_id=p.id LEFT JOIN youtube_videos v ON v.id=i.video_id AND v.is_embeddable=1 AND v.broadcast_type IN ("video","completed") AND v.last_checked_at>=? AND v.channel_id IN (SELECT id FROM youtube_channels WHERE church_id=p.tenant_id AND is_active=1) WHERE p.tenant_id=? AND p.status="published" GROUP BY p.id,p.title,p.description,p.display_order ORDER BY p.display_order,p.id LIMIT 30', [gmdate('Y-m-d H:i:s',time()-28*86400),$tenant]);
    }

    public function playlistVideos(int $tenant, int $playlist): array {
        return $this->rows('SELECT v.id,v.title,v.thumbnail_url,v.published_at,v.duration,v.broadcast_type,c.name channel_name,t.name church_name FROM video_playlists p JOIN video_playlist_items i ON i.playlist_id=p.id JOIN youtube_videos v ON v.id=i.video_id JOIN youtube_channels c ON c.id=v.channel_id JOIN tenants t ON t.id=c.church_id WHERE p.id=? AND p.tenant_id=? AND p.status="published" AND c.church_id=p.tenant_id AND c.is_active=1 AND v.is_embeddable=1 AND v.broadcast_type IN ("video","completed") AND v.last_checked_at>=? ORDER BY i.display_order,v.published_at DESC,v.id DESC LIMIT 100', [$playlist,$tenant,gmdate('Y-m-d H:i:s',time()-28*86400)]);
    }

    public function contact(int $tenant): array {
        $rows = $this->rows('SELECT t.id,t.name,t.description,t.logo,c.address,c.email,c.phone,c.hours,c.website FROM tenants t LEFT JOIN church_contacts c ON c.tenant_id=t.id WHERE t.id=? LIMIT 1', [$tenant]);
        return $rows[0] ?? [];
    }

    public function donationMethods(int $tenant): array {
        return $this->rows('SELECT id,label,instructions,currency FROM donation_methods WHERE tenant_id=? AND is_active=1 AND is_verified=1 ORDER BY id', [$tenant]);
    }

    public function createPrayer(int $tenant, array $data): void {
        $this->run('INSERT INTO prayer_requests(tenant_id,member_id,name,phone,email,category,message,anonymous,details,confidential_requested,recontact_requested) VALUES(?,?,?,?,?,?,?,?,?,?,?)', [$tenant,$data['member_id'],$data['name'],$data['phone'],$data['email'],null,$data['message'],0,$data['details'],$data['confidential_requested'],$data['recontact_requested']]);
    }

    public function adminList(string $type, int $tenant, array $filter = []): array {
        $table = match ($type) {
            'announcements' => 'announcements', 'playlists' => 'video_playlists',
            'prayers' => 'prayer_requests', 'donations' => 'donation_transactions',
            'methods' => 'donation_methods', default => throw new \InvalidArgumentException('TYPE_INVALID'),
        };
        $where = 'tenant_id=?'; $args = [$tenant];
        if (in_array($type, ['prayers','donations'], true) && isset($filter['status']) && is_string($filter['status']) && preg_match('/^[a-z_]{2,20}$/D', $filter['status'])) {
            $where .= ' AND status=?'; $args[] = $filter['status'];
        }
        if ($type === 'announcements') $where .= ' AND content_type="announcement"';
        if ($type === 'donations') {
            foreach (['from' => '>=', 'to' => '<='] as $key => $op) {
                if (isset($filter[$key]) && is_string($filter[$key]) && preg_match('/^\d{4}-\d{2}-\d{2}$/D', $filter[$key])) {
                    $where .= ' AND DATE(created_at)'.$op.'?'; $args[] = $filter[$key];
                }
            }
        }
        return $this->rows('SELECT * FROM '.$table.' WHERE '.$where.' ORDER BY id DESC LIMIT 200', $args);
    }

    public function adminFind(string $type, int $tenant, int $id): ?array {
        $table = match ($type) { 'announcements'=>'announcements', 'playlists'=>'video_playlists', 'methods'=>'donation_methods', default=>throw new \InvalidArgumentException('TYPE_INVALID') };
        return $this->rows('SELECT * FROM '.$table.' WHERE tenant_id=? AND id=?'.($type==='announcements'?' AND content_type="announcement"':'').' LIMIT 1', [$tenant,$id])[0] ?? null;
    }

    public function saveAnnouncement(int $tenant, ?int $id, array $d): int {
        $args = [$d['title'],$d['description'],$d['category'],$d['image_url'],$d['action_url'],$d['starts_at'],$d['ends_at'],$d['display_order'],$d['status']];
        if ($id === null) {
            $this->run('INSERT INTO announcements(title,description,category,image_url,action_url,starts_at,ends_at,display_order,status,tenant_id) VALUES(?,?,?,?,?,?,?,?,?,?)', [...$args,$tenant]);
            return (int)$this->db->lastInsertId();
        }
        $this->run('UPDATE announcements SET title=?,description=?,category=?,image_url=?,action_url=?,starts_at=?,ends_at=?,display_order=?,status=? WHERE id=? AND tenant_id=? AND content_type="announcement"', [...$args,$id,$tenant]);
        return $id;
    }

    public function savePlaylist(int $tenant, ?int $id, array $d): int {
        if ($id === null) {
            $this->run('INSERT INTO video_playlists(tenant_id,title,description,status,display_order) VALUES(?,?,?,?,?)', [$tenant,$d['title'],$d['description'],$d['status'],$d['display_order']]);
            return (int)$this->db->lastInsertId();
        }
        $this->run('UPDATE video_playlists SET title=?,description=?,status=?,display_order=? WHERE id=? AND tenant_id=?', [$d['title'],$d['description'],$d['status'],$d['display_order'],$id,$tenant]);
        return $id;
    }

    public function setPlaylistVideos(int $tenant, int $playlist, array $ids): void {
        $this->db->beginTransaction();
        try {
            $this->run('DELETE FROM video_playlist_items WHERE playlist_id=? AND playlist_id IN (SELECT id FROM video_playlists WHERE tenant_id=?)', [$playlist,$tenant]);
            foreach ($ids as $position => $id) {
                $this->run('INSERT INTO video_playlist_items(playlist_id,video_id,display_order) SELECT ?,v.id,? FROM youtube_videos v JOIN youtube_channels c ON c.id=v.channel_id WHERE v.id=? AND c.church_id=? AND c.is_active=1 AND v.is_embeddable=1 AND v.broadcast_type IN ("video","completed")', [$playlist,$position,$id,$tenant]);
            }
            $this->db->commit();
        } catch (\Throwable $e) { $this->db->rollBack(); throw $e; }
    }

    public function playlistItemIds(int $tenant, int $playlist): array {
        return array_map('intval', array_column($this->rows('SELECT i.video_id FROM video_playlist_items i JOIN video_playlists p ON p.id=i.playlist_id WHERE p.tenant_id=? AND p.id=? ORDER BY i.display_order', [$tenant,$playlist]), 'video_id'));
    }

    public function videoOptions(int $tenant): array {
        return $this->rows('SELECT v.id,v.title,c.name channel_name FROM youtube_videos v JOIN youtube_channels c ON c.id=v.channel_id WHERE c.church_id=? AND c.is_active=1 AND v.is_embeddable=1 AND v.broadcast_type IN ("video","completed") ORDER BY v.published_at DESC,v.id DESC LIMIT 200', [$tenant]);
    }

    public function saveContact(int $tenant, array $d): void {
        $this->db->beginTransaction();
        try{
            $this->run('UPDATE tenants SET name=?,description=?,logo=? WHERE id=?',[$d['name'],$d['description'],$d['logo'],$tenant]);
            $this->run('INSERT INTO church_contacts(tenant_id,address,email,phone,hours,website) VALUES(?,?,?,?,?,?) ON DUPLICATE KEY UPDATE address=VALUES(address),email=VALUES(email),phone=VALUES(phone),hours=VALUES(hours),website=VALUES(website)', [$tenant,$d['address'],$d['email'],$d['phone'],$d['hours'],$d['website']]);
            $this->db->commit();
        }catch(\Throwable $e){if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }

    public function saveMethod(int $tenant, ?int $id, array $d): int {
        if ($id === null) {
            $this->run('INSERT INTO donation_methods(tenant_id,label,instructions,currency,is_verified,is_active) VALUES(?,?,?,?,?,?)', [$tenant,$d['label'],$d['instructions'],$d['currency'],$d['is_verified'],$d['is_active']]);
            return (int)$this->db->lastInsertId();
        }
        $this->run('UPDATE donation_methods SET label=?,instructions=?,currency=?,is_verified=?,is_active=? WHERE id=? AND tenant_id=?', [$d['label'],$d['instructions'],$d['currency'],$d['is_verified'],$d['is_active'],$id,$tenant]);
        return $id;
    }

    public function updatePrayer(int $tenant, int $id, string $status): int {
        return $this->run('UPDATE prayer_requests SET status=? WHERE id=? AND tenant_id=?', [$status,$id,$tenant]);
    }

    public function deletePrayer(int $tenant, int $id): int {
        return $this->run('DELETE FROM prayer_requests WHERE id=? AND tenant_id=?', [$id,$tenant]);
    }

    public function remove(string $type, int $tenant, int $id): int {
        $table = match ($type) { 'announcements'=>'announcements', 'playlists'=>'video_playlists', 'methods'=>'donation_methods', default=>throw new \InvalidArgumentException('TYPE_INVALID') };
        return $this->run('DELETE FROM '.$table.' WHERE id=? AND tenant_id=?'.($type==='announcements'?' AND content_type="announcement"':''), [$id,$tenant]);
    }
}
