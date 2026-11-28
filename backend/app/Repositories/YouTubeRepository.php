<?php
declare(strict_types=1);
namespace Chbp\Repositories;

use Chbp\Services\YouTube\Normalizer;
use Chbp\Services\YouTube\YouTubeException;
use PDO;

final class YouTubeRepository {
    public function __construct(private PDO $db) {}
    private function rows(string $sql, array $params = []): array {
        $stmt = $this->db->prepare($sql); $stmt->execute($params); return $stmt->fetchAll(PDO::FETCH_ASSOC);
    }
    private function execute(string $sql, array $params = []): void {
        $stmt = $this->db->prepare($sql); $stmt->execute($params);
    }
    public function channels(?int $church, bool $activeOnly = false): array {
        $where = []; $params = [];
        if ($church !== null) { $where[] = 'c.church_id=?'; $params[] = $church; }
        if ($activeOnly) $where[] = 'c.is_active=1 AND c.church_id IS NOT NULL';
        return $this->rows('SELECT c.*,t.name church_name FROM youtube_channels c LEFT JOIN tenants t ON t.id=c.church_id'.($where ? ' WHERE '.implode(' AND ', $where) : '').' ORDER BY c.last_discovered_at ASC, c.id ASC', $params);
    }
    public function channel(int $id, ?int $church): array {
        $sql = 'SELECT * FROM youtube_channels WHERE id=?'; $params = [$id];
        if ($church !== null) { $sql .= ' AND church_id=?'; $params[] = $church; }
        return $this->rows($sql, $params)[0] ?? throw new YouTubeException('CHANNEL_NOT_FOUND', 404);
    }
    public function saveChannel(array $item, ?int $church): int {
        $id = (string)($item['id'] ?? '');
        if (!preg_match('/^UC[A-Za-z0-9_-]{22}$/D', $id) || empty($item['contentDetails']['relatedPlaylists']['uploads'])) throw new YouTubeException('CHANNEL_NOT_FOUND', 422);
        if ($church !== null && !$this->rows('SELECT id FROM tenants WHERE id=?', [$church])) throw new YouTubeException('CHURCH_NOT_FOUND', 422);
        $existing = $this->rows('SELECT * FROM youtube_channels WHERE youtube_channel_id=?', [$id])[0] ?? null;
        if ($existing && (string)$existing['church_id'] !== (string)$church) throw new YouTubeException('CHANNEL_ALREADY_ASSIGNED', 409);
        $s = $item['snippet'] ?? []; $now = gmdate('Y-m-d H:i:s');
        $values = [$s['title'] ?? $id, 'https://www.youtube.com/channel/'.$id, Normalizer::thumbnail($s['thumbnails'] ?? []), $s['description'] ?? '', $item['contentDetails']['relatedPlaylists']['uploads'], $now];
        if ($existing) {
            $this->execute('UPDATE youtube_channels SET name=?,url=?,logo_url=?,description=?,uploads_playlist_id=?,updated_at=?,last_error=NULL WHERE id=?', [...$values, $existing['id']]);
            return (int)$existing['id'];
        }
        $this->execute('INSERT INTO youtube_channels(name,url,logo_url,description,uploads_playlist_id,updated_at,youtube_channel_id,church_id,created_at) VALUES(?,?,?,?,?,?,?,?,?)', [...$values, $id, $church, $now]);
        return (int)$this->db->lastInsertId();
    }
    public function configure(int $id, ?int $scope, ?int $church, bool $active, bool $primary): void {
        $this->channel($id, $scope);
        if ($scope !== null && $church !== $scope) throw new YouTubeException('FORBIDDEN', 403);
        if ($church !== null && !$this->rows('SELECT id FROM tenants WHERE id=?', [$church])) throw new YouTubeException('CHURCH_NOT_FOUND', 422);
        if ($primary && (!$active || $church === null)) throw new YouTubeException('PRIMARY_REQUIRES_ACTIVE_CHURCH', 422);
        $this->db->beginTransaction();
        try {
            if ($primary) $this->execute('UPDATE youtube_channels SET is_primary=0 WHERE church_id=?', [$church]);
            $this->execute('UPDATE youtube_channels SET church_id=?,is_active=?,is_primary=?,updated_at=? WHERE id=?', [$church, (int)$active, (int)$primary, gmdate('Y-m-d H:i:s'), $id]);
            $this->db->commit();
        } catch (\Throwable $e) { $this->db->rollBack(); throw $e; }
    }
    public function churchOptions(): array { return $this->rows('SELECT id,name FROM tenants ORDER BY name'); }
    public function health(?int $church): array {
        $channels = $this->channels($church, true);
        $errors = count(array_filter($channels, static fn($c)=>!empty($c['last_error'])));
        $times = array_values(array_filter(array_column($channels,'last_synced_at')));
        sort($times);
        $oldest = $times ? (strtotime($times[0].' UTC') ?: 0) : 0;
        return ['sync_state'=>!$channels ? 'empty' : ($errors ? 'degraded' : (count($times) < count($channels) ? 'pending' : ($oldest < time() - 900 ? 'stale' : 'ready'))),
            'last_synced_at'=>$times ? str_replace(' ','T',$times[count($times)-1]).'Z' : null];
    }
    public function markChannel(int $id, ?string $error, bool $success = false): void {
        $this->execute('UPDATE youtube_channels SET last_error=?'.($success ? ',last_synced_at=?' : '').' WHERE id=?', $success ? [$error, gmdate('Y-m-d H:i:s'), $id] : [$error, $id]);
    }
    public function discovery(int $id): void { $this->execute('UPDATE youtube_channels SET last_discovered_at=? WHERE id=?', [gmdate('Y-m-d H:i:s'), $id]); }
    public function cursor(int $id, ?string $token): void { $this->execute('UPDATE youtube_channels SET uploads_cursor=? WHERE id=?', [$token, $id]); }
    public function candidates(int $channel, bool $liveOnly): array {
        return $this->rows('SELECT youtube_video_id FROM youtube_videos WHERE channel_id=?'.($liveOnly ? " AND broadcast_type IN ('live','upcoming','unknown')" : '').($liveOnly ? " ORDER BY CASE broadcast_type WHEN 'live' THEN 0 WHEN 'upcoming' THEN 1 ELSE 2 END,last_checked_at ASC,id ASC" : ' ORDER BY last_checked_at ASC,id ASC').' LIMIT 200', [$channel]);
    }
    public function videoState(int $channel, string $youtubeId): ?array {
        return $this->rows('SELECT broadcast_type,last_checked_at,actual_end_at FROM youtube_videos WHERE channel_id=? AND youtube_video_id=?', [$channel, $youtubeId])[0] ?? null;
    }
    public function saveVideo(int $channel, array $item, int $observed): bool {
        $v = Normalizer::video($item); $id = $v['youtube_video_id'];
        if (!preg_match('/^[A-Za-z0-9_-]{11}$/D', $id)) throw new YouTubeException('INVALID_API_RESPONSE');
        $existing = $this->rows('SELECT channel_id,broadcast_type FROM youtube_videos WHERE youtube_video_id=?', [$id])[0] ?? null;
        if ($existing && (int)$existing['channel_id'] !== $channel) throw new YouTubeException('VIDEO_CHANNEL_MISMATCH', 422);
        $v += ['channel_id'=>$channel,'last_checked_at'=>gmdate('Y-m-d H:i:s', $observed),'updated_at'=>gmdate('Y-m-d H:i:s')];
        if ($existing) {
            $set = implode(',', array_map(static fn($key) => "$key=?", array_keys($v)));
            $this->execute('UPDATE youtube_videos SET '.$set.' WHERE youtube_video_id=?', [...array_values($v), $id]);
        } else {
            $this->execute('INSERT INTO youtube_videos('.implode(',', array_keys($v)).') VALUES('.implode(',', array_fill(0, count($v), '?')).')', array_values($v));
        }
        return $v['broadcast_type'] === 'live' && ($existing['broadcast_type'] ?? '') !== 'live';
    }
    public function missing(int $channel, string $id, int $observed): void {
        $this->execute("UPDATE youtube_videos SET broadcast_type='unavailable',is_embeddable=0,last_checked_at=?,updated_at=? WHERE channel_id=? AND youtube_video_id=?", [gmdate('Y-m-d H:i:s', $observed), gmdate('Y-m-d H:i:s'), $channel, $id]);
    }
    public function startLog(int $channel, string $action): int {
        $this->execute('INSERT INTO youtube_sync_logs(channel_id,action,started_at) VALUES(?,?,?)', [$channel, $action, gmdate('Y-m-d H:i:s')]);
        return (int)$this->db->lastInsertId();
    }
    public function finishLog(int $id, int $videos, int $lives, int $quota, ?string $error): void {
        $this->execute('UPDATE youtube_sync_logs SET ended_at=?,videos_detected=?,new_lives_detected=?,quota_consumed_est=?,errors=? WHERE id=?', [gmdate('Y-m-d H:i:s'), $videos, $lives, $quota, $error, $id]);
    }
    public function logs(?int $church): array {
        return $this->rows('SELECT l.* FROM youtube_sync_logs l JOIN youtube_channels c ON c.id=l.channel_id'.($church !== null ? ' WHERE c.church_id=?' : '').' ORDER BY l.id DESC LIMIT 50', $church !== null ? [$church] : []);
    }
    public function catalog(?int $church, array $filter, ?int $id = null): array {
        $where = ['c.church_id IS NOT NULL','c.is_active=1']; $params = [];
        if ($church !== null) { $where[] = 'c.church_id=?'; $params[] = $church; }
        if ($id !== null) { $where[] = 'v.id=?'; $params[] = $id; }
        if (!empty($filter['channel_id'])) { $where[] = 'c.id=?'; $params[] = (int)$filter['channel_id']; }
        $type = $filter['type'] ?? 'replays';
        if ($id === null) {
            if ($type === 'live') {
                $where[] = "v.broadcast_type='live' AND v.actual_end_at IS NULL";
                $where[] = 'v.last_checked_at>=?';
                $params[] = gmdate('Y-m-d H:i:s', time() - 600);
            }
            elseif ($type === 'upcoming') $where[] = "v.broadcast_type='upcoming'";
            else $where[] = "v.broadcast_type IN ('video','completed')";
        }
        // API-derived metadata is not retained publicly indefinitely after sync outages.
        $where[] = 'v.last_checked_at>=?'; $params[] = gmdate('Y-m-d H:i:s', time() - 28 * 86400);
        if (!empty($filter['q'])) { $where[] = '(v.title LIKE ? OR v.description LIKE ?)'; $query = '%'.mb_substr((string)$filter['q'], 0, 100).'%'; array_push($params, $query, $query); }
        $clause = implode(' AND ', $where);
        $total = (int)$this->rows('SELECT COUNT(*) n FROM youtube_videos v JOIN youtube_channels c ON c.id=v.channel_id WHERE '.$clause, $params)[0]['n'];
        $page = max(1, min(10000, (int)($filter['page'] ?? 1))); $limit = min(50, max(1, (int)($filter['per_page'] ?? 20))); $offset = ($page - 1) * $limit;
        $items = $this->rows('SELECT v.*,c.name channel_name,c.logo_url channel_logo_url,c.youtube_channel_id,c.church_id,t.name church_name,c.last_error FROM youtube_videos v JOIN youtube_channels c ON c.id=v.channel_id JOIN tenants t ON t.id=c.church_id WHERE '.$clause.' ORDER BY v.published_at DESC,v.id DESC LIMIT '.$limit.' OFFSET '.$offset, $params);
        $items = array_map(static function(array $row): array {
            $age = time() - (strtotime($row['last_checked_at'].' UTC') ?: 0);
            $freshFor = in_array($row['broadcast_type'], ['live','upcoming','unknown'], true) ? 600 : 86400;
            $row['stale'] = $age > $freshFor; $row['last_known_broadcast_type'] = $row['broadcast_type'];
            if ($row['stale'] && in_array($row['broadcast_type'], ['live','upcoming'], true)) $row['broadcast_type'] = 'unknown';
            $row['is_embeddable'] = (bool)$row['is_embeddable'];
            $row['watch_url'] = 'https://www.youtube.com/watch?v='.$row['youtube_video_id'];
            unset($row['last_error']);
            foreach (['published_at','scheduled_start_at','actual_start_at','actual_end_at','last_checked_at','updated_at'] as $key) $row[$key] = $row[$key] ? str_replace(' ', 'T', $row[$key]).'Z' : null;
            return $row;
        }, $items);
        return ['items'=>$items,'meta'=>['page'=>$page,'per_page'=>$limit,'total'=>$total,'has_more'=>$offset + count($items) < $total,'source'=>'database','stale'=>count(array_filter($items, static fn($v)=>$v['stale'])) > 0,'generated_at'=>gmdate(DATE_ATOM)]];
    }
}
