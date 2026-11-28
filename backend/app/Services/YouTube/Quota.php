<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

final class Quota {
    public function __construct(private StateStore $store, private array $config, private ?\Closure $clock = null) {}
    public function now(): int { return $this->clock ? ($this->clock)() : time(); }
    public function day(): string {
        return (new \DateTimeImmutable('@'.$this->now()))->setTimezone(new \DateTimeZone('America/Los_Angeles'))->format('Y-m-d');
    }
    public function snapshot(): array {
        return $this->store->update('quota:'.$this->day(), static fn(array &$s): array => $s + ['units'=>0,'operations'=>[],'blocked'=>false,'search_blocked'=>false]);
    }
    public function reserve(string $operation): int {
        // Google accounts for search.list in a separate daily call bucket.
        $cost = 1;
        $this->store->update('quota:'.$this->day(), function (array &$s) use ($operation, $cost): void {
            $s += ['units'=>0,'operations'=>[],'blocked'=>false,'search_blocked'=>false];
            if ($operation === 'search') {
                if ($s['search_blocked'] || ($s['operations']['search'] ?? 0) >= $this->config['search_daily_limit']) {
                    throw new YouTubeException('QUOTA_EXHAUSTED', 429);
                }
                $s['operations']['search'] = ($s['operations']['search'] ?? 0) + 1;
                return;
            }
            $limit = max(0, (int)$this->config['daily_budget'] - (int)$this->config['reserve_units']);
            if ($s['blocked'] || $s['units'] + $cost > $limit) {
                throw new YouTubeException('QUOTA_EXHAUSTED', 429);
            }
            $s['units'] += $cost;
            $s['operations'][$operation] = ($s['operations'][$operation] ?? 0) + 1;
        });
        // Sync logs record only units from the general bucket; search calls
        // remain visible through operations.search in the daily snapshot.
        return $operation === 'search' ? 0 : $cost;
    }
    public function block(string $operation): void {
        $this->store->update('quota:'.$this->day(), static function(array &$s) use ($operation): void {
            $s[$operation === 'search' ? 'search_blocked' : 'blocked'] = true;
        });
    }
}
