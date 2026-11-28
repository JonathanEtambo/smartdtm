<?php
declare(strict_types=1);
use Chbp\Services\Database;
use Chbp\Services\YouTube\Module;
use Chbp\Services\YouTube\SyncService;
use Chbp\Services\YouTube\YouTubeException;

if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
$config = require dirname(__DIR__).'/bootstrap/app.php';
$action = $argv[1] ?? '';
if (!in_array($action, SyncService::ACTIONS, true) && $action !== 'diagnose:live') {
    fwrite(STDERR, "Usage: php backend/bin/youtube-sync.php sync:channels|sync:videos|sync:live|sync:status|diagnose:live <channel_id>\n"); exit(2);
}
try {
    $module = new Module(Database::connect($config), $config['youtube']);
    if ($action === 'diagnose:live') {
        $channelId = filter_var($argv[2] ?? null, FILTER_VALIDATE_INT, ['options'=>['min_range'=>1]]);
        if (!is_int($channelId)) throw new YouTubeException('CHANNEL_REQUIRED', 422);
        echo json_encode($module->sync->diagnoseLive($channelId), JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT).PHP_EOL;
        exit(0);
    }
    $results = $module->sync->run($action);
    echo json_encode(['action'=>$action,'results'=>$results], JSON_UNESCAPED_UNICODE | JSON_PRETTY_PRINT).PHP_EOL;
    exit(count(array_filter($results, static fn($r)=>$r['error'] !== null)) ? 1 : 0);
} catch (Throwable $e) {
    fwrite(STDERR, json_encode(['error'=>$e instanceof YouTubeException ? $e->reason : 'SYNC_INTERNAL_ERROR']).PHP_EOL);
    exit(1);
}
