<?php
declare(strict_types=1);
namespace Chbp\Repositories;
use PDO;
final class ReplayRepository {
    public function __construct(private PDO $db) {}
    public function all(string $language='fr'): array {
        $sql="SELECT r.id,r.slug,r.video_type,r.duration_seconds,COALESCE(t.title,fr.title) title FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code=:lang LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code='fr' WHERE r.status='published' ORDER BY r.published_at DESC";
        $stmt=$this->db->prepare($sql);$stmt->execute(['lang'=>$language]);return $stmt->fetchAll();
    }
}
