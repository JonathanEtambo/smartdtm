<?php
declare(strict_types=1);
namespace Chbp\Services\YouTube;

use Chbp\Repositories\YouTubeRepository;
use PDO;

final class Module {
    public readonly StateStore $store;
    public readonly Quota $quota;
    public readonly ApiClient $api;
    public readonly YouTubeRepository $repo;
    public readonly SyncService $sync;
    public function __construct(PDO $db, #[\SensitiveParameter] array $config) {
        $this->store = new StateStore($config['storage']);
        $this->quota = new Quota($this->store, $config);
        $this->api = new ApiClient($config, $this->store, $this->quota);
        $this->repo = new YouTubeRepository($db);
        $this->sync = new SyncService($this->repo, $this->api, $this->store, $config);
    }
}
