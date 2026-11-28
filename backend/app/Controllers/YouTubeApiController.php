<?php
declare(strict_types=1);
namespace Chbp\Controllers;

use Chbp\Repositories\YouTubeRepository;
use Chbp\Support\Response;

final class YouTubeApiController {
    public function __construct(private YouTubeRepository $repo, private array $config) {}
    public function handle(string $path, string $method, array $query): never {
        if ($method !== 'GET') Response::error('METHOD_NOT_ALLOWED','Méthode non autorisée.',405);
        header('Cache-Control: public, max-age=30');
        foreach (['q','page','per_page','channel_id','church_id','type'] as $key) if (isset($query[$key]) && !is_scalar($query[$key])) Response::error('VALIDATION_ERROR','Invalid parameter.',422);
        $tenant = $this->config['tenant_id'] ?: null;
        if (isset($query['church_id']) && (!is_scalar($query['church_id']) || (int)$query['church_id'] < 1)) Response::error('VALIDATION_ERROR','Église invalide.',422);
        // Public scope is deployment-selected; query tenant_id cannot override it.
        if ($tenant !== null && isset($query['church_id']) && (int)$query['church_id'] !== $tenant) Response::error('NOT_FOUND','Église introuvable.',404);
        if ($tenant === null && isset($query['church_id'])) $tenant = (int)$query['church_id'];
        if ($path === '/api/youtube/channels') {
            $channels = array_map(static function(array $c): array {
                return array_intersect_key($c, array_flip(['id','youtube_channel_id','church_id','name','url','logo_url','description','is_primary','last_synced_at','church_name']));
            }, $this->repo->channels($tenant, true));
            usort($channels, static fn($a,$b)=>((int)$b['is_primary'] <=> (int)$a['is_primary']) ?: ((int)$a['id'] <=> (int)$b['id']));
            $page = max(1,min(10000,(int)($query['page'] ?? 1))); $per = min(50,max(1,(int)($query['per_page'] ?? 20)));
            Response::json(array_slice($channels,($page-1)*$per,$per),200,['page'=>$page,'per_page'=>$per,'total'=>count($channels),'has_more'=>$page*$per<count($channels),'api_enabled'=>$this->config['enabled']] + $this->repo->health($tenant));
        }
        $id = null;
        if ($path === '/api/youtube/live') $query['type'] = 'live';
        elseif (preg_match('#^/api/youtube/channels/(\d+)/videos$#D', $path, $m)) {
            $channel = $this->repo->channel((int)$m[1], $tenant);
            if (!(bool)$channel['is_active']) Response::error('NOT_FOUND','Chaîne introuvable.',404);
            $query['channel_id'] = (int)$m[1];
        } elseif (preg_match('#^/api/youtube/videos/(\d+)$#D', $path, $m)) $id = (int)$m[1];
        elseif ($path !== '/api/youtube/videos') Response::error('ENDPOINT_NOT_FOUND','Endpoint introuvable.',404);
        if (isset($query['type']) && !in_array($query['type'], ['live','upcoming','replays'], true)) Response::error('VALIDATION_ERROR','Filtre invalide.',422);
        foreach (['q','page','per_page','channel_id'] as $key) if (isset($query[$key]) && !is_scalar($query[$key])) Response::error('VALIDATION_ERROR','Paramètre invalide.',422);
        $result = $this->repo->catalog($tenant, $query, $id);
        $result['meta']['api_enabled'] = $this->config['enabled'];
        $result['meta']['sync_enabled'] = $this->config['sync_enabled'];
        $health=$this->repo->health($tenant);
        $result['meta'] += $health;
        $result['meta']['stale']=($result['meta']['stale']??false)||!in_array($health['sync_state'],['ready','empty'],true);
        if ($id !== null) {
            if (!$result['items']) Response::error('NOT_FOUND','Vidéo introuvable.',404);
            Response::json($result['items'][0],200,$result['meta']);
        }
        Response::json($result['items'],200,$result['meta']);
    }
}
