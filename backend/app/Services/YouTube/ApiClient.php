<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

final class ApiClient {
    public int $consumed = 0;
    public function __construct(
        #[\SensitiveParameter] private array $config,
        private StateStore $store,
        private Quota $quota,
        private ?\Closure $transport = null,
        private ?\Closure $sleep = null,
    ) {}

    public function request(string $resource, array $parameters, bool $fresh = false): array {
        if (!in_array($resource, ['channels','playlistItems','videos','search'], true)) throw new YouTubeException('INVALID_OPERATION', 422);
        if (!$this->config['enabled'] || $this->config['api_key'] === '') throw new YouTubeException('API_NOT_CONFIGURED');
        ksort($parameters);
        $cacheKey = hash('sha256', $resource.json_encode($parameters));
        if (!$fresh && ($cached = $this->store->cached($cacheKey, $this->quota->now())) !== null) return $cached;
        $cooldown = $this->store->update('api-cooldown', static fn(array &$s): int => (int)($s['until'] ?? 0));
        if ($cooldown > $this->quota->now()) throw new YouTubeException('API_BACKOFF', 429);
        for ($attempt = 0; $attempt < 3; $attempt++) {
            $this->consumed += $this->quota->reserve($resource);
            try {
                $response = $this->transport ? ($this->transport)($resource, $parameters) : $this->http($resource, $parameters);
            } catch (\Throwable) { $response = ['status'=>0,'body'=>[]]; }
            $status = (int)($response['status'] ?? 0);
            $body = $response['body'] ?? [];
            if ($status === 200 && is_array($body) && isset($body['items']) && is_array($body['items'])) {
                $body['_fetched_at'] = $this->quota->now();
                $this->store->cache($cacheKey, $body, $this->quota->now() + $this->config['cache_ttl']);
                return $body;
            }
            $reason = is_array($body) ? ($body['error']['errors'][0]['reason'] ?? '') : '';
            if (in_array($reason, ['quotaExceeded','dailyLimitExceeded'], true)) {
                $this->quota->block($resource); throw new YouTubeException('QUOTA_EXHAUSTED', 429);
            }
            if ($status === 429 || $status >= 500 || $status === 0) {
                $retryAfter = max(0, min(3600, (int)($response['retry_after'] ?? 0)));
                if ($attempt < 2 && $retryAfter <= 4) {
                    $delay = max($retryAfter, 1 << $attempt) * 1000000 + random_int(0, 200000);
                    $this->sleep ? ($this->sleep)($delay) : usleep($delay);
                    continue;
                }
                $until = $this->quota->now() + max(60, $retryAfter);
                $this->store->update('api-cooldown', static function(array &$s) use ($until): void { $s['until'] = $until; });
                throw new YouTubeException($status === 0 ? 'NETWORK_UNAVAILABLE' : 'UPSTREAM_UNAVAILABLE');
            }
            throw new YouTubeException(in_array($status, [400,401,403], true) ? 'API_ACCESS_DENIED' : 'INVALID_API_RESPONSE');
        }
        throw new YouTubeException('UPSTREAM_UNAVAILABLE');
    }

    private function http(string $resource, array $parameters): array {
        if (!function_exists('curl_init')) throw new YouTubeException('CURL_REQUIRED');
        // Fixed origin and no redirects: administrator URLs are never fetched.
        $handle = curl_init('https://www.googleapis.com/youtube/v3/'.$resource.'?'.http_build_query($parameters));
        $body = ''; $retryAfter = 0;
        curl_setopt_array($handle, [CURLOPT_FOLLOWLOCATION=>false, CURLOPT_CONNECTTIMEOUT=>5, CURLOPT_TIMEOUT=>15,
            CURLOPT_PROTOCOLS=>CURLPROTO_HTTPS, CURLOPT_SSL_VERIFYPEER=>true, CURLOPT_SSL_VERIFYHOST=>2,
            CURLOPT_HTTPHEADER=>['Accept: application/json','X-Goog-Api-Key: '.$this->config['api_key']],
            CURLOPT_WRITEFUNCTION=>static function($ch, string $part) use (&$body): int {
                if (strlen($body) + strlen($part) > 4 * 1024 * 1024) return 0;
                $body .= $part; return strlen($part);
            },
            CURLOPT_HEADERFUNCTION=>static function($ch, string $header) use (&$retryAfter): int {
                if (stripos($header, 'Retry-After:') === 0) {
                    $value = trim(substr($header, 12));
                    $retryAfter = ctype_digit($value) ? (int)$value : max(0, (strtotime($value) ?: time()) - time());
                }
                return strlen($header);
            },
        ]);
        $ok = curl_exec($handle);
        $status = $ok === false ? 0 : (int)curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
        curl_close($handle);
        // Never return transport diagnostics, request headers or raw upstream errors to a user/log.
        return ['status'=>$status,'body'=>json_decode($body, true),'retry_after'=>$retryAfter];
    }
}
