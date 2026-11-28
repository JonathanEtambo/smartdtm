<?php
declare(strict_types=1);
namespace Chbp\Services;

use PDO;

final class MemberAuthService {
    public function __construct(private PDO $db) {}

    public function register(int $tenant,string $email,string $password):array {
        $email=$this->email($email);
        if(strlen($password)<12||strlen($password)>512)throw new \InvalidArgumentException('PASSWORD_INVALID');
        $hash=password_hash($password,PASSWORD_DEFAULT);
        if($hash===false)throw new \RuntimeException('PASSWORD_HASH_FAILED');
        $s=$this->db->prepare('INSERT INTO smartdtm_members(tenant_id,email,password_hash,status) VALUES(:tenant,:email,:hash,"active")');
        try{$s->execute(['tenant'=>$tenant,'email'=>$email,'hash'=>$hash]);}
        catch(\PDOException $e){if((int)($e->errorInfo[1]??0)===1062)throw new \DomainException('EMAIL_ALREADY_REGISTERED');throw $e;}
        return $this->issue((int)$this->db->lastInsertId(),$tenant);
    }

    public function login(int $tenant,string $email,string $password):array {
        $email=$this->email($email);
        $s=$this->db->prepare('SELECT id,password_hash,status FROM smartdtm_members WHERE tenant_id=:tenant AND email=:email LIMIT 1');
        $s->execute(['tenant'=>$tenant,'email'=>$email]);$row=$s->fetch(PDO::FETCH_ASSOC);
        if(!$row||$row['status']!=='active'||!password_verify($password,(string)$row['password_hash']))throw new \DomainException('INVALID_CREDENTIALS');
        if(password_needs_rehash((string)$row['password_hash'],PASSWORD_DEFAULT)){
            $this->db->prepare('UPDATE smartdtm_members SET password_hash=:hash WHERE id=:id AND tenant_id=:tenant')->execute(['hash'=>password_hash($password,PASSWORD_DEFAULT),'id'=>$row['id'],'tenant'=>$tenant]);
        }
        return $this->issue((int)$row['id'],$tenant);
    }

    public function authenticate(int $tenant,?string $bearer):?array {
        if(!is_string($bearer)||!preg_match('/^[a-f0-9]{64}$/D',$bearer))return null;
        $s=$this->db->prepare('SELECT m.id,m.tenant_id,m.email FROM smartdtm_member_tokens t JOIN smartdtm_members m ON m.id=t.member_id WHERE t.token_hash=:hash AND t.revoked_at IS NULL AND t.expires_at>UTC_TIMESTAMP() AND m.tenant_id=:tenant AND m.status="active" LIMIT 1');
        $s->execute(['hash'=>hash('sha256',$bearer),'tenant'=>$tenant]);
        return $s->fetch(PDO::FETCH_ASSOC)?:null;
    }

    public function revoke(int $tenant,string $bearer):void {
        if(!preg_match('/^[a-f0-9]{64}$/D',$bearer))return;
        $s=$this->db->prepare('UPDATE smartdtm_member_tokens SET revoked_at=UTC_TIMESTAMP() WHERE token_hash=:hash AND member_id IN (SELECT id FROM smartdtm_members WHERE tenant_id=:tenant) AND revoked_at IS NULL');
        $s->execute(['hash'=>hash('sha256',$bearer),'tenant'=>$tenant]);
    }

    private function issue(int $member,int $tenant):array {
        $token=bin2hex(random_bytes(32));$expires=gmdate('Y-m-d H:i:s',time()+7*86400);
        $s=$this->db->prepare('INSERT INTO smartdtm_member_tokens(member_id,token_hash,expires_at) VALUES(:member,:hash,:expires)');
        $s->execute(['member'=>$member,'hash'=>hash('sha256',$token),'expires'=>$expires]);
        return ['member_id'=>$member,'tenant_id'=>$tenant,'access_token'=>$token,'token_type'=>'Bearer','expires_at'=>$expires.'Z'];
    }

    private function email(string $value):string {
        $value=mb_strtolower(trim($value));
        if(strlen($value)>255||!filter_var($value,FILTER_VALIDATE_EMAIL))throw new \InvalidArgumentException('EMAIL_INVALID');
        return $value;
    }
}
