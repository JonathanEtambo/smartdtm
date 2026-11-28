<?php
declare(strict_types=1);
namespace Chbp\Services;
use PDO;

final class AuthService {
    public function __construct(private PDO $db) {}
    public function attempt(string $email, string $password, string $ip): bool {
        $stmt = $this->db->prepare('SELECT * FROM users WHERE email=:email AND status="active" LIMIT 1');
        $stmt->execute(['email' => mb_strtolower(trim($email))]); $user = $stmt->fetch();
        $valid = $user && (!$user['locked_until'] || strtotime($user['locked_until']) <= time()) && password_verify($password, $user['password_hash']);
        if (!$valid) { $this->recordFailure($email, $ip, $user ?: null); return false; }
        session_regenerate_id(true);
        $_SESSION['user'] = ['id' => (int)$user['id'], 'tenant_id' => (int)$user['tenant_id'], 'email' => $user['email'], 'role' => $user['role']];
        $_SESSION['_last_activity']=time();
        $this->db->prepare('UPDATE users SET failed_login_count=0,locked_until=NULL,last_login_at=NOW() WHERE id=:id')->execute(['id' => $user['id']]);
        $this->audit((int)$user['tenant_id'], (int)$user['id'], 'login', $ip); return true;
    }
    private function recordFailure(string $email, string $ip, ?array $user): void {
        if ($user) $this->db->prepare('UPDATE users SET failed_login_count=failed_login_count+1,locked_until=IF(failed_login_count+1>=5,DATE_ADD(NOW(),INTERVAL 15 MINUTE),locked_until) WHERE id=:id')->execute(['id'=>$user['id']]);
        $this->audit($user ? (int)$user['tenant_id'] : null, $user ? (int)$user['id'] : null, 'login_failed', $ip, ['email_hash'=>hash('sha256', mb_strtolower($email))]);
    }
    public function logout(string $ip): void { if (isset($_SESSION['user'])) $this->audit($_SESSION['user']['tenant_id'], $_SESSION['user']['id'], 'logout', $ip); $_SESSION=[];if(session_status()===PHP_SESSION_ACTIVE){session_destroy();session_start();session_regenerate_id(true);} }
    private function audit(?int $tenant, ?int $user, string $action, string $ip, array $new=[]): void { $stmt=$this->db->prepare('INSERT INTO audit_logs(tenant_id,user_id,action,entity_type,new_values,ip_address,user_agent) VALUES(:tenant,:user,:action,"auth",:values,:ip,:ua)'); $stmt->execute(['tenant'=>$tenant,'user'=>$user,'action'=>$action,'values'=>json_encode($new),'ip'=>$ip,'ua'=>substr($_SERVER['HTTP_USER_AGENT']??'',0,500)]); }
}
