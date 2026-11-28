<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

use Chbp\Repositories\YouTubeRepository;

final class SyncService {
    public const ACTIONS = ['sync:channels','sync:videos','sync:live','sync:status'];
    public function __construct(private YouTubeRepository $repo, private ApiClient $api, private StateStore $store, private array $config) {}

    public function register(string $input, ?int $church): int {
        return $this->store->exclusive(function() use ($input, $church): int {
            $result = $this->api->request('channels', ['part'=>'snippet,contentDetails'] + Normalizer::channelInput($input));
            if (count($result['items']) !== 1) throw new YouTubeException('CHANNEL_NOT_FOUND', 422);
            return $this->repo->saveChannel($result['items'][0], $church);
        });
    }
    public function manualVideo(int $channelId, ?int $scope, string $input): array {
        if (!$this->config['sync_enabled']) throw new YouTubeException('SYNC_DISABLED');
        return $this->store->exclusive(function() use ($channelId, $scope, $input): array {
            $channel = $this->repo->channel($channelId, $scope);
            if (!(bool)$channel['is_active']) throw new YouTubeException('CHANNEL_INACTIVE', 422);
            return $this->logged($channel, 'manual:video', fn()=> $this->details($channel, [Normalizer::videoId($input)], true));
        });
    }
    public function manualLive(int $channelId, ?int $scope, string $input): array {
        if (!$this->config['sync_enabled']) throw new YouTubeException('SYNC_DISABLED');
        return $this->store->exclusive(function() use ($channelId, $scope, $input): array {
            $channel = $this->repo->channel($channelId, $scope);
            if (!(bool)$channel['is_active'] || $channel['church_id'] === null) throw new YouTubeException('CHANNEL_INACTIVE', 422);
            return $this->logged($channel, 'manual:live', function() use ($channel, $input): array {
                $id = Normalizer::videoId($input);
                $response = $this->api->request('videos', [
                    'part'=>'snippet,contentDetails,status,liveStreamingDetails', 'id'=>$id,
                ], true);
                $item = $response['items'][0] ?? null;
                if (!is_array($item) || ($item['id'] ?? '') !== $id) throw new YouTubeException('VIDEO_NOT_PUBLIC_OR_NOT_FOUND', 422);
                if (($item['snippet']['channelId'] ?? '') !== $channel['youtube_channel_id']) throw new YouTubeException('VIDEO_CHANNEL_MISMATCH', 422);
                $video = Normalizer::video($item);
                if ($video['broadcast_type'] !== 'live' || $video['actual_end_at'] !== null) throw new YouTubeException('VIDEO_NOT_LIVE', 422);
                $new = $this->repo->saveVideo((int)$channel['id'], $item, $response['_fetched_at']);
                return ['videos'=>1,'lives'=>$new ? 1 : 0];
            });
        });
    }
    public function diagnoseLive(int $channelId): array {
        if (!$this->config['sync_enabled']) throw new YouTubeException('SYNC_DISABLED');
        return $this->store->exclusive(function() use ($channelId): array {
            $channel = $this->repo->channel($channelId, null);
            if (!(bool)$channel['is_active'] || $channel['church_id'] === null) throw new YouTubeException('CHANNEL_INACTIVE', 422);
            $search = $this->api->request('search', [
                'part'=>'snippet', 'channelId'=>$channel['youtube_channel_id'],
                'eventType'=>'live', 'type'=>'video', 'maxResults'=>50,
            ], true);
            $ids = array_values(array_unique(array_filter(array_map(
                static fn($item)=>$item['id']['videoId'] ?? null, $search['items']),
                static fn($id)=>is_string($id) && preg_match('/^[A-Za-z0-9_-]{11}$/D', $id)
            )));
            $videos = [];
            if ($ids) {
                $response = $this->api->request('videos', [
                    'part'=>'snippet,contentDetails,status,liveStreamingDetails', 'id'=>implode(',', $ids),
                ], true);
                foreach ($response['items'] as $item) {
                    $id = (string)($item['id'] ?? '');
                    if (!in_array($id, $ids, true)) continue;
                    $state = Normalizer::video($item);
                    $belongs = ($item['snippet']['channelId'] ?? '') === $channel['youtube_channel_id'];
                    $videos[] = [
                        'youtube_video_id'=>$id, 'belongs_to_channel'=>$belongs,
                        'youtube_state'=>$state['broadcast_type'],
                        'actual_end_at'=>$state['actual_end_at'],
                        'database'=>$this->repo->videoState($channelId, $id),
                        'public_live_eligible'=>$belongs && $state['broadcast_type'] === 'live' && $state['actual_end_at'] === null,
                    ];
                }
            }
            return [
                'channel_id'=>$channelId, 'youtube_channel_id'=>$channel['youtube_channel_id'],
                'last_synced_at'=>$channel['last_synced_at'],
                'last_discovered_at'=>$channel['last_discovered_at'],
                'last_error'=>$channel['last_error'],
                'search_result_count'=>count($search['items']), 'videos'=>$videos,
            ];
        });
    }
    public function run(string $action, ?int $scope = null, ?int $channelId = null): array {
        if (!in_array($action, self::ACTIONS, true)) throw new YouTubeException('INVALID_ACTION', 422);
        if (!$this->config['sync_enabled']) throw new YouTubeException('SYNC_DISABLED');
        return $this->store->exclusive(function() use ($action, $scope, $channelId): array {
            $channels = $channelId !== null ? [$this->repo->channel($channelId, $scope)] : $this->repo->channels($scope, true);
            $results = [];
            foreach ($channels as $channel) {
                if (!(bool)$channel['is_active'] || $channel['church_id'] === null) continue;
                $results[] = $this->logged($channel, $action, fn()=> $this->syncChannel($channel, $action));
            }
            return $results;
        });
    }
    private function logged(array $channel, string $action, callable $operation): array {
        $log = $this->repo->startLog((int)$channel['id'], $action); $before = $this->api->consumed;
        $result = ['channel_id'=>(int)$channel['id'],'videos'=>0,'lives'=>0,'error'=>null];
        try {
            $result = array_replace($result, $operation());
            $this->repo->markChannel((int)$channel['id'], $result['error'], true);
        } catch (\Throwable $e) {
            $result['error'] = $e instanceof YouTubeException ? $e->reason : 'SYNC_INTERNAL_ERROR';
            $this->repo->markChannel((int)$channel['id'], $result['error']);
            error_log('youtube_sync '.$action.' channel='.(int)$channel['id'].' code='.$result['error']);
        } finally {
            $result['quota_consumed_est'] = $this->api->consumed - $before;
            $this->repo->finishLog($log, $result['videos'], $result['lives'], $result['quota_consumed_est'], $result['error']);
        }
        return $result;
    }
    private function syncChannel(array $channel, string $action): array {
        if ($action === 'sync:channels') {
            $result = $this->api->request('channels', ['part'=>'snippet,contentDetails','id'=>$channel['youtube_channel_id']]);
            if (count($result['items']) !== 1) throw new YouTubeException('CHANNEL_NOT_FOUND', 404);
            $this->repo->saveChannel($result['items'][0], (int)$channel['church_id']);
            return [];
        }
        $ids = [];
        if ($action === 'sync:videos') {
            $params = ['part'=>'contentDetails','playlistId'=>$channel['uploads_playlist_id'],'maxResults'=>50];
            $first = $this->api->request('playlistItems', $params);
            foreach ($first['items'] as $item) $ids[] = $item['contentDetails']['videoId'] ?? '';
            // Always discover the newest page, plus one historical page per pass.
            $cursor = $channel['uploads_cursor'] ?: ($first['nextPageToken'] ?? null);
            $next = null;
            if ($cursor) {
                $older = $this->api->request('playlistItems', $params + ['pageToken'=>$cursor]);
                foreach ($older['items'] as $item) $ids[] = $item['contentDetails']['videoId'] ?? '';
                $next = $older['nextPageToken'] ?? null;
            }
            $result = $this->details($channel, $ids);
            $this->repo->cursor((int)$channel['id'], $next);
            return $result;
        }
        $ids = array_column($this->repo->candidates((int)$channel['id'], $action === 'sync:live'), 'youtube_video_id');
        // Known broadcasts are always monitored before the expensive discovery step.
        $result = $this->details($channel, $ids);
        if ($action === 'sync:live' && (!$channel['last_discovered_at'] || (strtotime($channel['last_discovered_at'].' UTC') ?: 0) < time() - 2700)) {
            error_log('[LOSAMBO_LIVE] channel_id='.(int)$channel['id'].' discovery_started');
            $discovered = [];
            foreach (['live','upcoming'] as $type) {
                try {
                    $search = $this->api->request('search', ['part'=>'snippet','channelId'=>$channel['youtube_channel_id'],'eventType'=>$type,'type'=>'video','maxResults'=>50]);
                } catch (YouTubeException $e) {
                    if ($e->reason === 'QUOTA_EXHAUSTED') {
                        // Preserve successful known-live updates, report the discovery limitation.
                        $result['error'] = 'DISCOVERY_QUOTA_EXHAUSTED';
                        return $result;
                    }
                    throw $e;
                }
                foreach ($search['items'] as $item) $discovered[] = $item['id']['videoId'] ?? '';
            }
            $added = $this->details($channel, $discovered);
            error_log('[LOSAMBO_LIVE] channel_id='.(int)$channel['id'].' discovery_result_count='.count(array_unique($discovered)).' confirmed_live='.$added['lives']);
            $result['videos'] += $added['videos']; $result['lives'] += $added['lives'];
            $this->repo->discovery((int)$channel['id']);
        }
        return $result;
    }
    private function details(array $channel, array $ids, bool $manual = false): array {
        $ids = array_values(array_unique(array_filter($ids, static fn($id)=>is_string($id) && preg_match('/^[A-Za-z0-9_-]{11}$/D', $id))));
        $result = ['videos'=>0,'lives'=>0];
        foreach (array_chunk($ids, 50) as $batch) {
            $response = $this->api->request('videos', ['part'=>'snippet,contentDetails,status,liveStreamingDetails','id'=>implode(',', $batch)]);
            $found = [];
            foreach ($response['items'] as $item) {
                if (!in_array($item['id'] ?? '', $batch, true)) continue;
                if (($item['snippet']['channelId'] ?? '') !== $channel['youtube_channel_id']) throw new YouTubeException('VIDEO_CHANNEL_MISMATCH', 422);
                $found[] = $item['id'];
                if ($this->repo->saveVideo((int)$channel['id'], $item, $response['_fetched_at'])) $result['lives']++;
                $result['videos']++;
            }
            foreach (array_diff($batch, $found) as $id) $this->repo->missing((int)$channel['id'], $id, $response['_fetched_at']);
            if ($manual && !$found) throw new YouTubeException('VIDEO_NOT_PUBLIC_OR_NOT_FOUND', 422);
        }
        return $result;
    }
}
