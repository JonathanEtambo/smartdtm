<?php
declare(strict_types=1);
namespace Chbp\Controllers\Admin;

use Chbp\Services\YouTube\AdminAccess;
use Chbp\Services\YouTube\Module;
use Chbp\Services\YouTube\YouTubeException;
use Chbp\Support\RateLimiter;
use Chbp\Support\Response;
use PDO;

final class YouTubeController {
    public function __construct(private PDO $db, private Module $module, private array $config) {}
    public function handle(string $method): never {
        $scope = AdminAccess::scope($this->db, $_SESSION, $method === 'POST', is_string($_POST['_csrf'] ?? null) ? $_POST['_csrf'] : null);
        if (!in_array($method, ['GET','POST'], true)) Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
        $message = null;
        if ($method === 'POST') {
            $action = (string)($_POST['action'] ?? '');
            if (!RateLimiter::allow('youtube-admin:'.(int)$_SESSION['user']['id'], 10, 60, $this->config['storage'].'/rate-limit')) throw new YouTubeException('RATE_LIMITED', 429);
            if ($action === 'connectivity') {
                if (!RateLimiter::allow('youtube-connectivity', 3, 300, $this->config['storage'].'/rate-limit')) throw new YouTubeException('RATE_LIMITED', 429);
                $this->module->store->exclusive(fn()=> $this->module->api->request('channels', ['part'=>'id','id'=>'UC_x5XG1OV2P6uZZ5FSM9Ttw'], true));
                $message = 'Connexion à YouTube réussie.';
            } elseif ($action === 'register') {
                $church = $scope ?? ((int)($_POST['church_id'] ?? 0) ?: null);
                $id = $this->module->sync->register((string)($_POST['channel_input'] ?? ''), $church);
                $message = 'Chaîne validée et enregistrée (#'.$id.').';
            } elseif ($action === 'configure') {
                $id = (int)($_POST['channel_id'] ?? 0); $church = $scope ?? ((int)($_POST['church_id'] ?? 0) ?: null);
                $this->module->store->exclusive(fn()=> $this->module->repo->configure($id, $scope, $church, isset($_POST['is_active']), isset($_POST['is_primary'])));
                $message = 'Configuration enregistrée.';
            } elseif ($action === 'manual-video') {
                $result = $this->module->sync->manualVideo((int)($_POST['channel_id'] ?? 0), $scope, (string)($_POST['video_input'] ?? ''));
                $message = $result['error'] ?? 'Vidéo ajoutée ou actualisée.';
            } elseif ($action === 'manual-live') {
                $result = $this->module->sync->manualLive((int)($_POST['channel_id'] ?? 0), $scope, (string)($_POST['video_input'] ?? ''));
                $message = $result['error'] ?? 'Direct confirmé et actualisé.';
            } elseif (in_array($action, \Chbp\Services\YouTube\SyncService::ACTIONS, true)) {
                // Manual HTTP sync is bounded to one chosen channel. Global operations use CLI.
                $id = (int)($_POST['channel_id'] ?? 0);
                if ($id < 1) throw new YouTubeException('CHANNEL_REQUIRED', 422);
                $result = $this->module->sync->run($action, $scope, $id);
                $message = $result[0]['error'] ?? 'Synchronisation terminée.';
            } else throw new YouTubeException('INVALID_ACTION', 422);
        }
        $channels = $this->module->repo->channels($scope);
        $logs = $this->module->repo->logs($scope);
        $quota = $this->module->quota->snapshot();
        $searchLimit = (int)$this->config['search_daily_limit'];
        $churches = $scope === null ? $this->module->repo->churchOptions() : [];
        $active = count(array_filter($channels, static fn($c)=>(bool)$c['is_active']));
        $lives = 0;
        foreach (array_unique(array_filter(array_column($channels,'church_id'))) as $church) {
            $items = $this->module->repo->catalog((int)$church, ['type'=>'live','per_page'=>50])['items'];
            $lives += count(array_filter($items, static fn($v)=>$v['broadcast_type']==='live'));
        }
        Response::view('admin/youtube/index', compact('channels','logs','quota','searchLimit','churches','scope','message','active','lives') + ['enabled'=>$this->config['enabled'],'syncEnabled'=>$this->config['sync_enabled']]);
    }
}
