<?php
declare(strict_types=1);
namespace Chbp\Services;
use PDO;

final class ChannelStreamingService {
    public function __construct(private PDO $db,private array $config){}
    public function publicList(int $tenant,array $filters=[]):array {
        $this->expireStale();
        $where=['c.tenant_id=:tenant','c.is_visible=1','c.status="published"','c.rights_status IN ("owned","authorized","verified_public")','c.stream_url IS NOT NULL','c.stream_url<>""'];$args=['tenant'=>$tenant];
        foreach(['country'=>'country_code','language'=>'language','source_type'=>'source_type'] as $key=>$field)if(!empty($filters[$key])){$where[]="c.$field=:$key";$args[$key]=$key==='country'?strtoupper((string)$filters[$key]):$filters[$key];}
        if(!empty($filters['category'])){$where[]='(cat.slug=:category OR c.category_id=:category_id)';$args['category']=$filters['category'];$args['category_id']=ctype_digit((string)$filters['category'])?(int)$filters['category']:0;}
        if(isset($filters['featured'])&&$filters['featured']!==''){$where[]='c.is_featured=:featured';$args['featured']=(int)(bool)$filters['featured'];}
        $sql='SELECT c.id,c.name,c.slug,c.description,c.country_code,c.language,c.logo_url,c.stream_url,c.stream_type,c.source_type,c.availability_status status,c.availability_status,c.is_featured,cat.slug category,COALESCE(ct.name,cat.slug) category_name,(c.availability_status="online") is_live FROM channels c LEFT JOIN categories cat ON cat.id=c.category_id AND cat.tenant_id=c.tenant_id LEFT JOIN category_translations ct ON ct.category_id=cat.id AND ct.language_code="fr" WHERE '.implode(' AND ',$where).' ORDER BY c.is_featured DESC,c.display_order,c.id';
        $s=$this->db->prepare($sql);$s->execute($args);return $s->fetchAll();
    }
    public function publicFind(int $tenant,string $slug):?array {
        $s=$this->db->prepare('SELECT c.id,c.name,c.slug,c.description,c.country_code,c.language,c.logo_url,c.stream_url,c.stream_type,c.source_type,c.availability_status status,c.availability_status,c.is_featured,cat.slug category,COALESCE(ct.name,cat.slug) category_name,(c.availability_status="online") is_live FROM channels c LEFT JOIN categories cat ON cat.id=c.category_id AND cat.tenant_id=c.tenant_id LEFT JOIN category_translations ct ON ct.category_id=cat.id AND ct.language_code="fr" WHERE c.tenant_id=:tenant AND c.slug=:slug AND c.is_visible=1 AND c.status="published" AND c.rights_status IN ("owned","authorized","verified_public") AND c.stream_url IS NOT NULL AND c.stream_url<>"" LIMIT 1');
        $s->execute(['tenant'=>$tenant,'slug'=>$slug]);return $s->fetch()?:null;
    }
    public function channelPrograms(int $tenant,string $slug,bool $upcomingOnly=false):array {
        $where=$upcomingOnly?' AND p.end_at>=NOW()':'';
        $sql='SELECT p.id,p.channel_id,p.start_at,p.end_at,p.timezone,p.status,p.presenter,COALESCE(t.title,fr.title,"") title,COALESCE(t.description,fr.description,"") description FROM programs p JOIN channels c ON c.id=p.channel_id AND c.tenant_id=p.tenant_id LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code="fr" LEFT JOIN program_translations fr ON fr.program_id=p.id AND fr.language_code="fr" WHERE p.tenant_id=:tenant AND c.slug=:slug AND c.is_visible=1 AND p.deleted_at IS NULL'.$where.' ORDER BY p.start_at LIMIT 100';
        $s=$this->db->prepare($sql);$s->execute(['tenant'=>$tenant,'slug'=>$slug]);return $s->fetchAll();
    }
    public function channelReplays(int $tenant,string $slug):array {
        $sql='SELECT r.id,r.slug,r.video_type,r.video_url,r.thumbnail,r.duration_seconds,r.published_at,r.status,COALESCE(t.title,fr.title,"") title,COALESCE(t.short_description,fr.short_description,"") description FROM replays r JOIN channels c ON c.id=r.channel_id AND c.tenant_id=r.tenant_id LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code="fr" LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code="fr" WHERE r.tenant_id=:tenant AND c.slug=:slug AND c.is_visible=1 AND r.status="published" AND r.deleted_at IS NULL ORDER BY r.published_at DESC LIMIT 50';
        $s=$this->db->prepare($sql);$s->execute(['tenant'=>$tenant,'slug'=>$slug]);return array_map(fn(array $row):array=>$this->mediaUrls($row),$s->fetchAll());
    }
    public function currentPrograms(int $tenant):array {
        $s=$this->db->prepare('SELECT p.*,COALESCE(t.title,"") title,c.slug channel_slug,c.name channel_name FROM programs p JOIN channels c ON c.id=p.channel_id LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code="fr" WHERE p.tenant_id=:tenant AND c.is_visible=1 AND p.deleted_at IS NULL AND p.start_at<=NOW() AND p.end_at>NOW() AND p.status IN ("scheduled","live","published") ORDER BY p.start_at');$s->execute(['tenant'=>$tenant]);return $s->fetchAll();
    }
    public function upcomingPrograms(int $tenant):array {
        $s=$this->db->prepare('SELECT p.*,COALESCE(t.title,"") title,c.slug channel_slug,c.name channel_name FROM programs p JOIN channels c ON c.id=p.channel_id LEFT JOIN program_translations t ON t.program_id=p.id AND t.language_code="fr" WHERE p.tenant_id=:tenant AND c.is_visible=1 AND p.deleted_at IS NULL AND p.start_at>NOW() AND p.status IN ("scheduled","published") ORDER BY p.start_at LIMIT 100');$s->execute(['tenant'=>$tenant]);return $s->fetchAll();
    }
    public function replay(int $tenant,int $id):?array {
        $s=$this->db->prepare('SELECT r.*,COALESCE(t.title,fr.title,"") title,COALESCE(t.short_description,fr.short_description,"") description FROM replays r LEFT JOIN replay_translations t ON t.replay_id=r.id AND t.language_code="fr" LEFT JOIN replay_translations fr ON fr.replay_id=r.id AND fr.language_code="fr" WHERE r.tenant_id=:tenant AND r.id=:id AND r.status="published" AND r.deleted_at IS NULL LIMIT 1');$s->execute(['tenant'=>$tenant,'id'=>$id]);return $s->fetch()?:null;
    }
    public function heartbeat(string $token,array $payload):array {
        $expected=(string)($this->config['heartbeat_token']??'');
        if($expected===''||!hash_equals($expected,$token))throw new \DomainException('UNAUTHORIZED');
        $slug=(string)($payload['channel_slug']??'');$status=(string)($payload['status']??'');$url=(string)($payload['stream_url']??'');
        if(!preg_match('/^[a-z0-9]+(?:-[a-z0-9]+)*$/',$slug)||!in_array($status,['online','offline','maintenance'],true)||!$this->allowedUrl($url))throw new \InvalidArgumentException('INVALID_HEARTBEAT');
        $tenant=max(1,(int)($this->config['tenant_id']??1));
        $s=$this->db->prepare('UPDATE channels SET stream_url=:url,production_hls_url=:url2,last_heartbeat_at=NOW(),last_stream_error=NULL WHERE tenant_id=:tenant AND slug=:slug');
        $s->execute(['url'=>$url,'url2'=>$url,'tenant'=>$tenant,'slug'=>$slug]);
        if($s->rowCount()===0)throw new \OutOfBoundsException('CHANNEL_NOT_FOUND');
        return ['channel_slug'=>$slug,'status'=>$status,'received_at'=>date(DATE_ATOM)];
    }
    public function expireStale():int {
        // stream_status est piloté manuellement depuis l'administration.
        return 0;
    }
    private function allowedUrl(string $url):bool {
        if(!filter_var($url,FILTER_VALIDATE_URL)||!in_array(parse_url($url,PHP_URL_SCHEME),['http','https'],true)||!str_ends_with(strtolower(parse_url($url,PHP_URL_PATH)??''),'.m3u8'))return false;
        return in_array(strtolower(parse_url($url,PHP_URL_HOST)??''),array_map('strtolower',$this->config['allowed_hosts']??[]),true);
    }
    private function mediaUrls(array $row):array {
        foreach(['video_url','thumbnail'] as $field){$value=(string)($row[$field]??'');if($value!==''&&!filter_var($value,FILTER_VALIDATE_URL))$row[$field]=$this->origin().'/'.ltrim($value,'/');}
        return $row;
    }
    private function origin():string {
        $host=(string)($_SERVER['HTTP_HOST']??'smartdtm.invalid');
        if(!preg_match('/^[a-z0-9.-]+(?::\d+)?$/i',$host))$host='smartdtm.invalid';
        $https=($_SERVER['HTTPS']??'')==='on'||($_SERVER['HTTP_X_FORWARDED_PROTO']??'')==='https';
        return ($https?'https':'http').'://'.$host;
    }
}
