<?php
declare(strict_types=1);
namespace Chbp\Services;
use PDO;
final class AuditService {
    public function __construct(private PDO $db){}
    public function record(int $tenant,string $action,string $entity,?int $id,array $old=[],array $new=[]):void {$s=$this->db->prepare('INSERT INTO audit_logs(tenant_id,user_id,action,entity_type,entity_id,old_values,new_values,ip_address,user_agent) VALUES(:tenant,:user,:action,:entity,:id,:old,:new,:ip,:ua)');$s->execute(['tenant'=>$tenant,'user'=>$_SESSION['user']['id']??null,'action'=>$action,'entity'=>$entity,'id'=>$id,'old'=>$this->redact($old),'new'=>$this->redact($new),'ip'=>$_SERVER['REMOTE_ADDR']??'','ua'=>substr($_SERVER['HTTP_USER_AGENT']??'',0,500)]);}
    private function redact(array $data):string {$sensitive=['password','password_hash','token','secret','session','csrf','database_password'];array_walk_recursive($data,function(&$v,$k)use($sensitive){if(in_array(strtolower((string)$k),$sensitive,true))$v='[REDACTED]';});return json_encode($data,JSON_UNESCAPED_UNICODE)?:'{}';}
}
