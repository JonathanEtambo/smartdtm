<?php
declare(strict_types=1);
namespace Chbp\Repositories;
use Chbp\Support\Pagination;
use PDO;

final class AdminRepository {
    private const MODULES=[
        'channels'=>['table'=>'channels','search'=>['slug','name','short_name','country_code','language','source_name'],'sort'=>['id','slug','status','display_order','source_type','rights_status','availability_status'],'soft'=>false,'archive'=>'archived','restore'=>'published'],
        'programs'=>['table'=>'programs','search'=>['presenter'],'sort'=>['id','start_at','end_at','status'],'soft'=>true],
        'replays'=>['table'=>'replays','search'=>['slug','presenter'],'sort'=>['id','slug','status','published_at'],'soft'=>true],
        'news'=>['table'=>'news','search'=>['slug'],'sort'=>['id','slug','status','published_at'],'soft'=>false,'archive'=>'archived','restore'=>'draft'],
        'categories'=>['table'=>'categories','search'=>['slug'],'sort'=>['id','slug','status','display_order'],'soft'=>false,'archive'=>'inactive','restore'=>'active'],
        'users'=>['table'=>'users','search'=>['full_name','email'],'sort'=>['id','full_name','email','status'],'soft'=>false,'archive'=>'disabled','restore'=>'active'],
    ];
    public function __construct(private PDO $db){}
    public function list(string $module,int $tenant,array $query):array {
        $c=$this->config($module);$p=Pagination::from($query,$c['sort']);$alias=['channels'=>'c','programs'=>'p','news'=>'n','users'=>'u'][$module]??'x';
        $select=match($module){
            'channels'=>'c.*',
            'programs'=>'p.*,COALESCE(pt.title,p.presenter,"Programme") AS display_title,c.name AS channel_name',
            'news'=>'n.*,COALESCE(nt.title,n.slug) AS display_title,nt.summary,nt.language_code,u.full_name AS author_name,c.slug AS category_name',
            'users'=>'u.*',
            default=>"$alias.*"
        };
        $from=match($module){
            'channels'=>'channels c',
            'programs'=>'programs p LEFT JOIN channels c ON c.id=p.channel_id LEFT JOIN program_translations pt ON pt.program_id=p.id AND pt.language_code="fr"',
            'news'=>'news n LEFT JOIN news_translations nt ON nt.news_id=n.id AND nt.language_code="fr" LEFT JOIN users u ON u.id=n.author_id LEFT JOIN categories c ON c.id=n.category_id',
            'users'=>'users u',
            default=>$c['table'].' '.$alias
        };
        $where=["$alias.tenant_id=:tenant"];$args=['tenant'=>$tenant];
        if(($q=trim((string)($query['q']??'')))!==''){$parts=[];foreach($c['search'] as $i=>$field){$parts[]="$alias.$field LIKE :q$i";$args["q$i"]='%'.str_replace(['%','_'],['\\%','\\_'],$q).'%';}if($module==='programs')$parts[]='pt.title LIKE :qt';if($module==='news')$parts[]='nt.title LIKE :qt';if(in_array($module,['programs','news'],true))$args['qt']='%'.str_replace(['%','_'],['\\%','\\_'],$q).'%';$where[]='('.implode(' OR ',$parts).')';}
        if(!empty($query['status'])){$where[]="$alias.status=:status";$args['status']=$query['status'];}
        if(!empty($query['channel_id'])&&$module==='programs'){$where[]='p.channel_id=:channel';$args['channel']=(int)$query['channel_id'];}
        if(!empty($query['date'])&&$module==='programs'){$where[]='DATE(p.start_at)=:date';$args['date']=$query['date'];}
        if(isset($query['visibility'])&&$query['visibility']!==''&&$module==='channels'){$where[]='c.is_visible=:visible';$args['visible']=(int)$query['visibility'];}
        if(!empty($query['language'])&&$module==='channels'){$where[]='c.default_language=:language';$args['language']=$query['language'];}
        if(!empty($query['source_type'])&&$module==='channels'){$where[]='c.source_type=:source_type';$args['source_type']=$query['source_type'];}
        if(!empty($query['rights_status'])&&$module==='channels'){$where[]='c.rights_status=:rights_status';$args['rights_status']=$query['rights_status'];}
        if(!empty($query['availability_status'])&&$module==='channels'){$where[]='c.availability_status=:availability_status';$args['availability_status']=$query['availability_status'];}
        if(!empty($query['language'])&&$module==='news'){$where[]='nt.language_code=:language';$args['language']=$query['language'];}
        if(!empty($query['role'])&&$module==='users'){$where[]='u.role=:role';$args['role']=$query['role'];}
        if($c['soft'])$where[]="$alias.deleted_at IS NULL";
        $base=' FROM '.$from.' WHERE '.implode(' AND ',$where);$count=$this->db->prepare('SELECT COUNT(DISTINCT '.$alias.'.id)'.$base);$count->execute($args);
        $sort=$alias.'.'.$p['sort'];$stmt=$this->db->prepare('SELECT '.$select.$base.' ORDER BY '.$sort.' '.$p['direction'].' LIMIT '.$p['per'].' OFFSET '.$p['offset']);$stmt->execute($args);$total=(int)$count->fetchColumn();
        return ['items'=>$stmt->fetchAll(),'meta'=>$p+['total'=>$total,'total_pages'=>(int)ceil($total/$p['per'])],'stats'=>$this->moduleStats($module,$tenant),'channels'=>$module==='programs'?$this->channelOptions($tenant):[]];
    }
    public function find(string $module,int $tenant,int $id):?array {$c=$this->config($module);$s=$this->db->prepare('SELECT * FROM '.$c['table'].' WHERE id=:id AND tenant_id=:tenant LIMIT 1');$s->execute(['id'=>$id,'tenant'=>$tenant]);return $s->fetch()?:null;}
    public function dashboard(int $tenant):array {
        $counts=[];$queries=['channels_total'=>'SELECT COUNT(*) FROM channels WHERE tenant_id=:tenant AND status<>"archived"','channels_live'=>'SELECT COUNT(*) FROM channels WHERE tenant_id=:tenant AND stream_status="live"','channels_offline'=>'SELECT COUNT(*) FROM channels WHERE tenant_id=:tenant AND stream_status<>"live" AND status<>"archived"','programs_today'=>'SELECT COUNT(*) FROM programs WHERE tenant_id=:tenant AND deleted_at IS NULL AND DATE(start_at)=CURDATE()','programs_upcoming'=>'SELECT COUNT(*) FROM programs WHERE tenant_id=:tenant AND deleted_at IS NULL AND start_at>NOW()','replays_available'=>'SELECT COUNT(*) FROM replays WHERE tenant_id=:tenant AND deleted_at IS NULL AND status="published"','viewers_active'=>'SELECT COUNT(*) FROM live_viewer_sessions WHERE tenant_id=:tenant AND ended_at IS NULL AND playback_state IN("playing","buffering") AND last_seen_at>=DATE_SUB(NOW(),INTERVAL 90 SECOND)','viewer_sessions_today'=>'SELECT COUNT(*) FROM live_viewer_sessions WHERE tenant_id=:tenant AND started_at>=CURDATE()','viewer_peak_today'=>'SELECT COALESCE(MAX(peak_viewers),0) FROM live_viewer_daily_stats WHERE tenant_id=:tenant AND stat_date=CURDATE()'];
        $queries['programs_upcoming']='SELECT COUNT(*) FROM programs WHERE tenant_id=:tenant AND deleted_at IS NULL AND status IN ("scheduled","published") AND start_at>NOW()';
        $queries['replays_available']='SELECT COUNT(*) FROM replays WHERE tenant_id=:tenant AND deleted_at IS NULL AND status="published" AND encoding_status="ready" AND media_verified_at IS NOT NULL AND rights_confirmed_at IS NOT NULL';
        $queries['replays_processing']='SELECT COUNT(*) FROM replays WHERE tenant_id=:tenant AND deleted_at IS NULL AND encoding_status IN ("pending","running")';
        foreach($queries as $key=>$sql){try{$s=$this->db->prepare($sql);$s->execute(['tenant'=>$tenant]);$counts[$key]=(int)$s->fetchColumn();}catch(\PDOException $e){if(str_starts_with($key,'viewer')){$counts[$key]=0;error_log('CHBP viewer statistics unavailable until migration 010: '.$e->getMessage());}else throw $e;}}
        $s=$this->db->prepare('SELECT action,entity_type,entity_id,created_at FROM audit_logs WHERE tenant_id=:tenant ORDER BY created_at DESC LIMIT 8');$s->execute(['tenant'=>$tenant]);$counts['activities']=$s->fetchAll();
        $s=$this->db->prepare('SELECT name,slug,stream_status,last_heartbeat_at,last_stream_check_at,last_stream_error FROM channels WHERE tenant_id=:tenant ORDER BY COALESCE(last_heartbeat_at,last_stream_check_at) DESC LIMIT 1');$s->execute(['tenant'=>$tenant]);$counts['latest_stream']=$s->fetch()?:null;return $counts;
    }
    public function auditLog(int $tenant,int $limit=100,array $query=[]):array {$where=['a.tenant_id=:tenant'];$args=['tenant'=>$tenant];foreach(['action'=>'action','module'=>'entity_type'] as $key=>$field)if(!empty($query[$key])){$where[]="a.$field=:$key";$args[$key]=$query[$key];}if(!empty($query['user_id'])){$where[]='a.user_id=:user';$args['user']=(int)$query['user_id'];}if(!empty($query['date_from'])){$where[]='a.created_at>=:date_from';$args['date_from']=$query['date_from'].' 00:00:00';}if(!empty($query['date_to'])){$where[]='a.created_at<=:date_to';$args['date_to']=$query['date_to'].' 23:59:59';}$s=$this->db->prepare('SELECT a.id,a.action,a.entity_type,a.entity_id,a.ip_address,a.created_at,u.email FROM audit_logs a LEFT JOIN users u ON u.id=a.user_id WHERE '.implode(' AND ',$where).' ORDER BY a.created_at DESC LIMIT '.max(1,min(200,$limit)));$s->execute($args);return $s->fetchAll();}
    public function auditEntry(int $tenant,int $id):?array {$s=$this->db->prepare('SELECT a.id,a.action,a.entity_type,a.entity_id,a.ip_address,a.created_at,a.old_values,a.new_values,u.email FROM audit_logs a LEFT JOIN users u ON u.id=a.user_id WHERE a.tenant_id=:tenant AND a.id=:id LIMIT 1');$s->execute(['tenant'=>$tenant,'id'=>$id]);$row=$s->fetch();if(!$row)return null;foreach(['old_values','new_values'] as $field){$data=json_decode((string)($row[$field]??''),true);$row[$field]=$this->redact(is_array($data)?$data:[]);}return $row;}
    public function tenantSettings(int $tenant):array {$s=$this->db->prepare('SELECT id,name,app_name,short_name,description,logo,primary_color,secondary_color,accent_color,default_language,enabled_languages,timezone,email,phone,website,status FROM tenants WHERE id=:tenant LIMIT 1');$s->execute(['tenant'=>$tenant]);return $s->fetch()?:[];}
    public function create(string $module,int $tenant,array $data):int {$c=$this->config($module);$data=['tenant_id'=>$tenant]+$data;$fields=array_keys($data);$sql='INSERT INTO '.$c['table'].'(`'.implode('`,`',$fields).'`) VALUES(:'.implode(',:',$fields).')';$s=$this->db->prepare($sql);$s->execute($data);return (int)$this->db->lastInsertId();}
    public function update(string $module,int $tenant,int $id,array $data):bool {$c=$this->config($module);$sets=[];foreach(array_keys($data) as $f)$sets[]="`$f`=:$f";$data['id']=$id;$data['tenant']=$tenant;$s=$this->db->prepare('UPDATE '.$c['table'].' SET '.implode(',',$sets).' WHERE id=:id AND tenant_id=:tenant');$s->execute($data);return $s->rowCount()>0;}
    public function archive(string $module,int $tenant,int $id,bool $restore):bool {$c=$this->config($module);$field=$c['soft']?'deleted_at':'status';$value=$c['soft']?($restore?null:date('Y-m-d H:i:s')):($restore?($c['restore']??'active'):($c['archive']??'archived'));$s=$this->db->prepare('UPDATE '.$c['table']." SET $field=:value WHERE id=:id AND tenant_id=:tenant");$s->execute(['value'=>$value,'id'=>$id,'tenant'=>$tenant]);return $s->rowCount()>0;}
    private function moduleStats(string $module,int $tenant):array {$queries=match($module){'channels'=>['total'=>'COUNT(*)','live'=>'SUM(stream_status="live")','offline'=>'SUM(stream_status<>"live")','hidden'=>'SUM(is_visible=0)'],'programs'=>['total'=>'COUNT(*)','scheduled'=>'SUM(status="scheduled")','live'=>'SUM(status="live")','completed'=>'SUM(status="completed")'],'news'=>['total'=>'COUNT(*)','draft'=>'SUM(status="draft")','scheduled'=>'SUM(status="scheduled")','published'=>'SUM(status="published")'],'users'=>['total'=>'COUNT(*)','active'=>'SUM(status="active")','disabled'=>'SUM(status="disabled")','admins'=>'SUM(role IN ("super_admin","tenant_admin"))'],default=>['total'=>'COUNT(*)']};$table=$this->config($module)['table'];$parts=[];foreach($queries as $key=>$expression)$parts[]="$expression AS `$key`";$s=$this->db->prepare('SELECT '.implode(',',$parts).' FROM '.$table.' WHERE tenant_id=:tenant');$s->execute(['tenant'=>$tenant]);return array_map('intval',$s->fetch()?:[]);}
    private function channelOptions(int $tenant):array {$s=$this->db->prepare('SELECT id,COALESCE(name,slug) name FROM channels WHERE tenant_id=:tenant AND status<>"archived" ORDER BY name');$s->execute(['tenant'=>$tenant]);return $s->fetchAll();}
    private function redact(array $data):array {foreach($data as $key=>$value){if(preg_match('/password|hash|token|secret|cookie|authorization|session/i',(string)$key))$data[$key]='[MASQUÃ‰]';elseif(is_array($value))$data[$key]=$this->redact($value);}return $data;}
    public function recordStreamCheck(int $tenant,int $id,array $result):void {$detected=(string)($result['status']??'offline');$availability=$detected==='live'?'online':($detected==='misconfigured'?'unknown':'offline');$s=$this->db->prepare('UPDATE channels SET last_stream_check_at=NOW(),last_checked_at=NOW(),availability_status=:availability,last_online_at=IF(:availability2="online",NOW(),last_online_at),last_stream_error=:error WHERE id=:id AND tenant_id=:tenant');$s->execute(['availability'=>$availability,'availability2'=>$availability,'error'=>$detected==='live'?null:(string)($result['message']??'Flux indisponible'),'id'=>$id,'tenant'=>$tenant]);}
    private function config(string $module):array {return self::MODULES[$module]??throw new \InvalidArgumentException('UNKNOWN_MODULE');}
}
