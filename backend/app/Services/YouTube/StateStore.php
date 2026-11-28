<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

/** Private local disk, one shared directory for HTTP and CLI on a single host. */
final class StateStore {
    public function __construct(private string $directory) {
        if (!is_dir($directory) && !@mkdir($directory, 0700, true) && !is_dir($directory)) {
            throw new YouTubeException('STORAGE_UNAVAILABLE');
        }
    }

    public function update(string $key, callable $callback): mixed {
        $file = $this->directory.'/'.hash('sha256', $key).'.json';
        $lock = @fopen($file.'.lock', 'c+');
        if (!$lock) throw new YouTubeException('STORAGE_UNAVAILABLE');
        try {
            if (!flock($lock, LOCK_EX)) throw new YouTubeException('STORAGE_UNAVAILABLE');
            $raw = is_file($file) ? file_get_contents($file) : '{}';
            $state = json_decode($raw ?: '{}', true);
            if (!is_array($state)) throw new YouTubeException('STORAGE_CORRUPT');
            $result = $callback($state);
            $temporary = $file.'.'.bin2hex(random_bytes(6)).'.tmp';
            if (file_put_contents($temporary, json_encode($state, JSON_THROW_ON_ERROR), LOCK_EX) === false
                || !@rename($temporary, $file)) {
                if (is_file($temporary)) @unlink($temporary);
                throw new YouTubeException('STORAGE_UNAVAILABLE');
            }
            return $result;
        } finally {
            flock($lock, LOCK_UN);
            fclose($lock);
        }
    }

    public function exclusive(callable $callback): mixed {
        $handle = @fopen($this->directory.'/sync.lock', 'c+');
        if (!$handle) throw new YouTubeException('STORAGE_UNAVAILABLE');
        try {
            if (!flock($handle, LOCK_EX | LOCK_NB)) throw new YouTubeException('SYNC_BUSY', 409);
            return $callback();
        } finally { flock($handle, LOCK_UN); fclose($handle); }
    }

    public function cached(string $key, int $now): ?array {
        return $this->update('cache:'.$key, static function (array &$s) use ($now): ?array {
            return ($s['expires'] ?? 0) > $now && isset($s['data']) ? $s['data'] : null;
        });
    }

    public function cache(string $key, array $value, int $expires): void {
        $this->update('cache:'.$key, static function (array &$s) use ($value, $expires): void {
            $s = ['expires'=>$expires, 'data'=>$value];
        });
    }
}
