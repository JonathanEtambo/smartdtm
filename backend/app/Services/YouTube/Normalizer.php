<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

final class Normalizer {
    public static function channelInput(string $input): array {
        $input = trim($input);
        if (preg_match('/^UC[A-Za-z0-9_-]{22}$/D', $input)) return ['id'=>$input];
        if (str_starts_with($input, '@') && preg_match('/^@[\p{L}\p{N}_.\-·]{3,30}$/uD', $input)) return ['forHandle'=>$input];
        $url = parse_url($input);
        if (!$url || ($url['scheme'] ?? '') !== 'https' || !in_array(strtolower($url['host'] ?? ''), ['youtube.com','www.youtube.com','m.youtube.com'], true)
            || isset($url['user']) || isset($url['pass']) || isset($url['port'])) throw new YouTubeException('CHANNEL_FORMAT_REQUIRES_CONFIRMATION', 422);
        $path = rawurldecode(rtrim($url['path'] ?? '', '/'));
        if (preg_match('#^/channel/(UC[A-Za-z0-9_-]{22})(?:/(?:videos|streams|featured))?$#D', $path, $m)) return ['id'=>$m[1]];
        if (preg_match('#^/(@[\p{L}\p{N}_.\-·]{3,30})(?:/(?:videos|streams|featured))?$#uD', $path, $m)) return ['forHandle'=>$m[1]];
        throw new YouTubeException('CHANNEL_FORMAT_REQUIRES_CONFIRMATION', 422);
    }
    public static function videoId(string $input): string {
        $input = trim($input);
        if (preg_match('/^[A-Za-z0-9_-]{11}$/D', $input)) return $input;
        $url = parse_url($input);
        if (!$url || ($url['scheme'] ?? '') !== 'https' || isset($url['user']) || isset($url['port'])) throw new YouTubeException('INVALID_VIDEO_URL', 422);
        $host = strtolower($url['host'] ?? ''); $id = '';
        if ($host === 'youtu.be') $id = trim($url['path'] ?? '', '/');
        elseif (in_array($host, ['www.youtube.com','youtube.com','m.youtube.com'], true)) {
            parse_str($url['query'] ?? '', $query);
            if (($url['path'] ?? '') === '/watch') $id = is_string($query['v'] ?? null) ? $query['v'] : '';
            elseif (preg_match('#^/(?:live|shorts|embed)/([A-Za-z0-9_-]{11})/?$#D', $url['path'] ?? '', $m)) $id = $m[1];
        }
        if (!preg_match('/^[A-Za-z0-9_-]{11}$/D', $id)) throw new YouTubeException('INVALID_VIDEO_URL', 422);
        return $id;
    }
    public static function date(?string $value): ?string {
        if (!$value) return null;
        try { return (new \DateTimeImmutable($value))->setTimezone(new \DateTimeZone('UTC'))->format('Y-m-d H:i:s'); }
        catch (\Exception) { return null; }
    }
    public static function thumbnail(array $thumbnails): ?string {
        foreach (['high','medium','default'] as $size) {
            $url = $thumbnails[$size]['url'] ?? '';
            $parts = parse_url($url);
            $host = strtolower($parts['host'] ?? '');
            if (($parts['scheme'] ?? '') === 'https' && ($host === 'i.ytimg.com' || str_ends_with($host, '.ytimg.com') || $host === 'yt3.ggpht.com' || $host === 'yt3.googleusercontent.com')) return $url;
        }
        return null;
    }
    public static function video(array $item): array {
        $snippet = $item['snippet'] ?? []; $status = $item['status'] ?? []; $live = $item['liveStreamingDetails'] ?? [];
        $state = 'unknown';
        if (($status['privacyStatus'] ?? '') !== 'public' || in_array($status['uploadStatus'] ?? '', ['deleted','failed','rejected'], true)) $state = 'unavailable';
        elseif (!empty($live['actualEndTime'])) $state = ($status['uploadStatus'] ?? '') === 'processed' ? 'completed' : 'unknown';
        elseif (($snippet['liveBroadcastContent'] ?? '') === 'live') $state = 'live';
        elseif (($snippet['liveBroadcastContent'] ?? '') === 'upcoming') $state = 'upcoming';
        elseif (($snippet['liveBroadcastContent'] ?? '') === 'none' && empty($live['actualStartTime']) && ($status['uploadStatus'] ?? '') === 'processed') $state = 'video';
        $seconds = 0;
        try {
            $duration = new \DateInterval($item['contentDetails']['duration'] ?? 'PT0S');
            $seconds = $duration->d * 86400 + $duration->h * 3600 + $duration->i * 60 + $duration->s;
        } catch (\Exception) {}
        return [
            'youtube_video_id'=>(string)($item['id'] ?? ''), 'title'=>(string)($snippet['title'] ?? ''),
            'description'=>(string)($snippet['description'] ?? ''), 'thumbnail_url'=>self::thumbnail($snippet['thumbnails'] ?? []),
            'published_at'=>self::date($snippet['publishedAt'] ?? null), 'broadcast_type'=>$state,
            'duration'=>$seconds, 'is_embeddable'=>!empty($status['embeddable']) ? 1 : 0,
            'scheduled_start_at'=>self::date($live['scheduledStartTime'] ?? null),
            'actual_start_at'=>self::date($live['actualStartTime'] ?? null), 'actual_end_at'=>self::date($live['actualEndTime'] ?? null),
        ];
    }
}
