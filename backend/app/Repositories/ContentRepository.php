<?php
declare(strict_types=1);
namespace Chbp\Repositories;
use Chbp\Services\ShareLinkService;
use Chbp\Services\ScheduleService;
use Chbp\Support\ApiLanguage;
use PDO;

final class ContentRepository {
    public function __construct(private PDO $db,private array $languages=['fr','en','ru'],private string $defaultLanguage='fr') {}
    public function channels(int $tenant): array { $s=$this->db->prepare('SELECT c.*,ct.name,ct.description FROM channels c LEFT JOIN channel_translations ct ON ct.channel_id=c.id AND ct.language_code="fr" WHERE c.tenant_id=:tenant AND c.status="published" ORDER BY c.display_order,c.id');$s->execute(['tenant'=>$tenant]);return $s->fetchAll(); }
    public function find(string $resource,int $tenant,int $id): ?array { if($resource==='replays')return $this->replay($tenant,$id);if($resource==='programs'){$s=$this->db->prepare('SELECT p.*,t.title,t.description FROM programs p LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code="fr" WHERE p.id=:id AND p.tenant_id=:tenant AND p.deleted_at IS NULL AND p.status IN ("scheduled","published","live","completed") LIMIT 1');$s->execute(['id'=>$id,'tenant'=>$tenant]);return $s->fetch()?:null;}$tables=['channels'=>'channels','news'=>'news'];if(!isset($tables[$resource]))return null;$stmt=$this->db->prepare('SELECT * FROM '.$tables[$resource].' WHERE id=:id AND tenant_id=:tenant LIMIT 1');$stmt->execute(['id'=>$id,'tenant'=>$tenant]);return $stmt->fetch()?:null; }
    public function replay(int $tenant,int $id):?array {
        $sql='SELECT r.id,r.tenant_id,r.channel_id,r.program_id,r.slug,r.video_type,r.video_url,r.thumbnail,r.duration_seconds,r.view_count,r.published_at,r.status,r.original_language,r.download_allowed,r.encoding_status,r.output_file_bytes,r.output_sha256,r.media_version,COALESCE(t.title,fr.title,r.slug) title,COALESCE(t.short_description,fr.short_description,"") short_description FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code="fr" LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code="fr" WHERE r.tenant_id=:tenant AND r.id=:id AND r.status="published" AND r.encoding_status="ready" AND r.media_verified_at IS NOT NULL AND r.rights_confirmed_at IS NOT NULL AND (r.published_at IS NULL OR r.published_at<=:now) AND (r.available_until IS NULL OR r.available_until>:now_until) AND r.deleted_at IS NULL LIMIT 1';
        $s=$this->db->prepare($sql);$s->execute(['tenant'=>$tenant,'id'=>$id,'now'=>gmdate('Y-m-d H:i:s'),'now_until'=>gmdate('Y-m-d H:i:s')]);$row=$s->fetch();
        return $row&&$this->isHostedReplay($row)?$this->mediaUrls($row)+['source_type'=>'SMARTDTM_HOSTED_REPLAY','download_allowed'=>(bool)$row['download_allowed']]:null;
    }
    public function programs(int $tenant,array $query): array { [$limit,$offset]=$this->page($query);$where=['p.tenant_id=:tenant','p.deleted_at IS NULL','p.status IN ("scheduled","published","live","completed")'];$args=['tenant'=>$tenant,'lang'=>$this->language($query)];if(!empty($query['channel_id'])){$where[]='p.channel_id=:channel';$args['channel']=(int)$query['channel_id'];}if(!empty($query['date'])){$where[]='DATE(p.start_at)=:date';$args['date']=$query['date'];}if(!empty($query['upcoming'])){$where[]='p.start_at>=:now';$where[]='p.status IN ("scheduled","published")';$args['now']=(new \DateTimeImmutable('now',new \DateTimeZone($this->tenantTimezone($tenant))))->format('Y-m-d H:i:s');}$sql='SELECT p.*,COALESCE(t.title,fr.title,"") title,COALESCE(t.description,fr.description,"") description FROM programs p LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code=:lang LEFT JOIN program_translations fr ON fr.program_id=p.id AND fr.language_code="fr" WHERE '.implode(' AND ',$where).' ORDER BY p.start_at LIMIT '.(int)$limit.' OFFSET '.(int)$offset;$s=$this->db->prepare($sql);$s->execute($args);return array_map([$this,'programTimes'],$s->fetchAll()); }
    public function replays(int $tenant,array $query): array {
        [$limit,$offset]=$this->page($query);
        $where='r.tenant_id=:tenant AND r.status="published" AND r.encoding_status="ready" AND r.deleted_at IS NULL AND r.media_verified_at IS NOT NULL AND r.rights_confirmed_at IS NOT NULL AND (r.published_at IS NULL OR r.published_at<=:now) AND (r.available_until IS NULL OR r.available_until>:now_until) AND ((r.video_type="mp4" AND (r.video_url LIKE :local_mp4 OR r.video_url LIKE :relative_mp4 OR r.video_url LIKE :remote_mp4)) OR (r.video_type="hls" AND (r.video_url LIKE :local_hls OR r.video_url LIKE :relative_hls OR r.video_url LIKE :remote_hls)))';
        $args=['tenant'=>$tenant,'now'=>gmdate('Y-m-d H:i:s'),'now_until'=>gmdate('Y-m-d H:i:s'),'local_mp4'=>'/uploads/replays/'.$tenant.'/%.mp4','relative_mp4'=>'uploads/replays/'.$tenant.'/%.mp4','remote_mp4'=>$this->origin().'/%'.'.mp4','local_hls'=>'/uploads/replays/'.$tenant.'/%.m3u8','relative_hls'=>'uploads/replays/'.$tenant.'/%.m3u8','remote_hls'=>$this->origin().'/%'.'.m3u8'];
        $search=trim((string)($query['q']??''));
        if($search!==''){$where.=' AND (t.title LIKE :search OR fr.title LIKE :search_fr OR r.slug LIKE :search_slug)';$term='%'.str_replace(['%','_'],['\\%','\\_'],mb_substr($search,0,100)).'%';$args+=['search'=>$term,'search_fr'=>$term,'search_slug'=>$term];}
        $sql='SELECT r.id,r.tenant_id,r.channel_id,r.program_id,r.slug,r.video_type,r.video_url,r.thumbnail,r.duration_seconds,r.view_count,r.published_at,r.status,r.original_language,r.download_allowed,r.encoding_status,r.output_file_bytes,r.output_sha256,r.media_version,COALESCE(t.title,fr.title,r.slug) title,COALESCE(t.short_description,fr.short_description,"") short_description FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code=:lang LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code="fr" WHERE '.$where.' ORDER BY r.published_at DESC,r.id DESC';
        $result=[];$eligible=0;$scanned=0;
        do {
            $s=$this->db->prepare($sql.' LIMIT 100 OFFSET '.(int)$scanned);$s->execute($args+['lang'=>$this->language($query)]);
            $batch=$s->fetchAll();
            foreach($batch as $row){if(!$this->isHostedReplay($row))continue;if($eligible++<$offset)continue;$result[]=$this->mediaUrls($row)+['source_type'=>'SMARTDTM_HOSTED_REPLAY','download_allowed'=>(bool)$row['download_allowed']];if(count($result)>=$limit)return $result;}
            $scanned+=count($batch);
        }while(count($batch)===100);
        return $result;
    }
    private function isHostedReplay(array $row):bool {
        $type=(string)($row['video_type']??'');if(!in_array($type,['mp4','hls'],true))return false;
        if($this->secureMedia()&&$type!=='mp4')return false;
        $url=(string)($row['video_url']??'');$parts=parse_url($url);if(!is_array($parts)||isset($parts['query'])||isset($parts['fragment']))return false;
        $path=(string)($parts['path']??'');if(!str_ends_with(strtolower($path),$type==='mp4'?'.mp4':'.m3u8')||str_contains(rawurldecode($path),'..'))return false;
        if(str_starts_with($url,'uploads/replays/'))$url='/'.$url;
        $tenant=(int)($row['tenant_id']??0);
        if(str_starts_with($url,'/uploads/replays/')){
            if($tenant<1||!str_starts_with($url,'/uploads/replays/'.$tenant.'/'))return false;
            $configuredRoot=$this->secureMedia()?($_ENV['SMARTDTM_VIDEO_PROTECTED_ROOT']??getenv('SMARTDTM_VIDEO_PROTECTED_ROOT')):($_ENV['SMARTDTM_VIDEO_PUBLIC_ROOT']??getenv('SMARTDTM_VIDEO_PUBLIC_ROOT'));
            $root=is_string($configuredRoot)&&$configuredRoot!==''?$configuredRoot:($this->secureMedia()?dirname(__DIR__,2).'/storage/private/video-delivery':dirname(__DIR__,2).'/public');
            $base=realpath($root);$file=realpath(rtrim($root,'/\\').str_replace('/',DIRECTORY_SEPARATOR,$url));
            if($base===false||$file===false)return false;
            $base=str_replace('\\','/',$base);$file=str_replace('\\','/',$file);
            if(DIRECTORY_SEPARATOR==='\\'){$base=strtolower($base);$file=strtolower($file);}
            return str_starts_with($file,rtrim($base,'/').'/')&&is_file($file)&&is_readable($file)&&filesize($file)>0;
        }
        if($this->secureMedia())return false;
        if(preg_match('#^/uploads/replays/([0-9]+)/#D',$path,$match)&&((int)$match[1]!==$tenant))return false;
        $site=parse_url(getenv('SMARTDTM_VOD_SITE_URL')?:'https://live.fermekilo6.com');$media=parse_url($url);
        return is_array($site)&&is_array($media)&&($media['scheme']??'')==='https'&&($media['host']??'')===($site['host']??'')&&!isset($media['user'])&&!isset($media['pass'])&&!isset($media['port']);
    }
    public function categories(int $tenant,string $lang): array { $s=$this->db->prepare('SELECT c.*,COALESCE(t.name,fr.name,"") name,COALESCE(t.description,fr.description,"") description FROM categories c LEFT JOIN category_translations t ON t.category_id=c.id AND t.language_code=:lang LEFT JOIN category_translations fr ON fr.category_id=c.id AND fr.language_code="fr" WHERE c.tenant_id=:tenant AND c.status="active" ORDER BY c.display_order');$s->execute(['tenant'=>$tenant,'lang'=>$lang]);return $s->fetchAll(); }
    public function news(int $tenant,array $query): array { [$limit,$offset]=$this->page($query);$s=$this->db->prepare('SELECT n.*,COALESCE(t.title,fr.title,"") title,COALESCE(t.summary,fr.summary,"") summary FROM news n LEFT JOIN news_translations t ON t.news_id=n.id AND t.language_code=:lang LEFT JOIN news_translations fr ON fr.news_id=n.id AND fr.language_code="fr" WHERE n.tenant_id=:tenant AND n.status="published" AND (n.published_at IS NULL OR n.published_at<=NOW()) ORDER BY n.published_at DESC LIMIT '.(int)$limit.' OFFSET '.(int)$offset);$s->execute(['tenant'=>$tenant,'lang'=>$this->language($query)]);return $s->fetchAll(); }
    public function live(int $tenant,int $channel): ?array { $s=$this->db->prepare('SELECT * FROM channels WHERE id=:id AND tenant_id=:tenant LIMIT 1');$s->execute(['id'=>$channel,'tenant'=>$tenant]);$c=$s->fetch();if(!$c)return null;$schedule=(new ScheduleService($this->db))->currentAndNext($tenant,$channel);return ['channel_id'=>$channel,'is_available'=>$c['stream_status']==='live','hls_url'=>$c['production_hls_url']?:$c['local_hls_url'],'web_player_url'=>$c['web_player_url'],'current_program'=>$schedule['current_program'],'next_program'=>$schedule['next_program'],'last_checked_at'=>$c['last_stream_check_at']]; }
    public function search(int $tenant,string $q,string $lang): array { $term='%'.str_replace(['%','_'],['\\%','\\_'],$q).'%';$sql='SELECT "replay" type,r.id,COALESCE(t.title,fr.title,"") title FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code=:lang LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code="fr" WHERE r.tenant_id=:tenant AND r.status="published" AND (t.title LIKE :q OR fr.title LIKE :q OR r.presenter LIKE :q) LIMIT 25';$s=$this->db->prepare($sql);$s->execute(['lang'=>$lang,'tenant'=>$tenant,'q'=>$term]);return $s->fetchAll(); }
    private function mediaUrls(array $row):array {foreach(['video_url','thumbnail'] as $field){$value=(string)($row[$field]??'');if($field==='video_url'&&$this->secureMedia()){$row[$field]=$this->origin().'/api/v1/media/replays/'.(int)$row['id'].'/stream';continue;}if($value!==''&&!filter_var($value,FILTER_VALIDATE_URL))$row[$field]=$this->origin().'/'.ltrim($value,'/');}if(isset($row['thumbnail']))$row['thumbnail_url']=$row['thumbnail'];$key=$_ENV['SMARTDTM_SHARE_KEY']??getenv('SMARTDTM_SHARE_KEY');if(is_string($key)&&preg_match('/^[a-f0-9]{64}$/iD',$key))$row['share_url']=$this->origin().'/v/'.(new ShareLinkService($key))->encode((int)$row['tenant_id'],(int)$row['id']);return $row;}
    private function secureMedia():bool {return filter_var($_ENV['SMARTDTM_SECURE_MEDIA']??getenv('SMARTDTM_SECURE_MEDIA')?:'false',FILTER_VALIDATE_BOOL);}
    private function origin():string {$site=getenv('SMARTDTM_VOD_SITE_URL')?:'https://live.fermekilo6.com';$parts=parse_url($site);if(!is_array($parts)||($parts['scheme']??'')!=='https'||empty($parts['host']))return 'https://live.fermekilo6.com';return 'https://'.$parts['host'];}
    private function programTimes(array $row):array {try{$zone=new \DateTimeZone((string)($row['timezone']??'Africa/Kinshasa'));foreach(['start_at'=>'starts_at','end_at'=>'ends_at'] as $source=>$target){$date=\DateTimeImmutable::createFromFormat('!Y-m-d H:i:s',(string)$row[$source],$zone);$row[$target]=$date?$date->format(DATE_ATOM):null;}}catch(\Throwable){$row['starts_at']=null;$row['ends_at']=null;}return $row;}
    private function tenantTimezone(int $tenant):string {$s=$this->db->prepare('SELECT timezone FROM tenants WHERE id=:id');$s->execute(['id'=>$tenant]);$value=(string)($s->fetchColumn()?:'Africa/Kinshasa');try{new \DateTimeZone($value);return $value;}catch(\Throwable){return 'Africa/Kinshasa';}}
    private function page(array $q): array {$per=max(1,min(100,(int)($q['per_page']??20)));$page=max(1,(int)($q['page']??1));return [$per,($page-1)*$per];}
    private function language(array $q): string {return ApiLanguage::resolve($q,$this->languages,$this->defaultLanguage);}
}
