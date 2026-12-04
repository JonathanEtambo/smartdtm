<?php
declare(strict_types=1);
namespace Chbp\Repositories;

use PDO;

final class AppReleaseRepository {
    public function __construct(private PDO $db) {}

    public function create(int $tenant, array $item): int {
        $sql='INSERT INTO smartdtm_app_releases (tenant_id,app_key,platform,version_name,build_number,channel,release_notes,minimum_os_version,file_name,storage_key,file_size,sha256,status,created_by) VALUES (:tenant,\'smartdtm\',:platform,:version,:build,:channel,:notes,:minimum,:file_name,:storage_key,:file_size,:sha256,\'draft\',:created_by)';
        $stmt=$this->db->prepare($sql);
        $stmt->execute(['tenant'=>$tenant,'platform'=>$item['platform'],'version'=>$item['version_name'],'build'=>$item['build_number'],'channel'=>$item['channel'],'notes'=>$item['release_notes'],'minimum'=>$item['minimum_os_version'],'file_name'=>$item['file_name'],'storage_key'=>$item['storage_key'],'file_size'=>$item['file_size'],'sha256'=>$item['sha256'],'created_by'=>$item['created_by']]);
        return (int)$this->db->lastInsertId();
    }

    public function find(int $tenant,int $id):?array {
        $stmt=$this->db->prepare('SELECT * FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND id=:id LIMIT 1');
        $stmt->execute(['tenant'=>$tenant,'id'=>$id]);
        return $stmt->fetch(PDO::FETCH_ASSOC)?:null;
    }

    public function latest(int $tenant,string $platform):?array {
        $stmt=$this->db->prepare('SELECT * FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND platform=:platform AND channel=\'stable\' AND status=\'published\' ORDER BY build_number DESC,id DESC LIMIT 1');
        $stmt->execute(['tenant'=>$tenant,'platform'=>$platform]);
        return $stmt->fetch(PDO::FETCH_ASSOC)?:null;
    }

    public function history(int $tenant,int $limit=30):array {
        $stmt=$this->db->prepare('SELECT id,platform,version_name,build_number,channel,release_notes,minimum_os_version,file_name,file_size,sha256,published_at FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND status=\'published\' ORDER BY published_at DESC,id DESC LIMIT '.max(1,min(100,$limit)));
        $stmt->execute(['tenant'=>$tenant]);
        return $stmt->fetchAll(PDO::FETCH_ASSOC);
    }

    public function adminList(int $tenant):array {
        $stmt=$this->db->prepare('SELECT * FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' ORDER BY created_at DESC,id DESC LIMIT 100');
        $stmt->execute(['tenant'=>$tenant]);
        return $stmt->fetchAll(PDO::FETCH_ASSOC);
    }

    public function stats(int $tenant):array {
        $stmt=$this->db->prepare('SELECT COUNT(*) AS versions,COALESCE(SUM(completed_transfers),0) AS completed_transfers,MAX(published_at) AS last_published_at FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\'');
        $stmt->execute(['tenant'=>$tenant]);
        return $stmt->fetch(PDO::FETCH_ASSOC)?:['versions'=>0,'completed_transfers'=>0,'last_published_at'=>null];
    }

    public function publish(int $tenant,int $id):bool {
        $this->db->beginTransaction();
        try {
            $this->lockTenant($tenant);
            $item=$this->lock($tenant,$id);
            if(!$item||$item['status']!=='draft'){$this->db->rollBack();return false;}
            $stmt=$this->db->prepare('SELECT version_name,build_number FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND platform=:platform AND channel=:channel AND status IN (\'published\',\'archived\')');
            $stmt->execute(['tenant'=>$tenant,'platform'=>$item['platform'],'channel'=>$item['channel']]);
            foreach($stmt->fetchAll(PDO::FETCH_ASSOC) as $previous){
                if((int)$item['build_number']<=(int)$previous['build_number']||version_compare((string)$item['version_name'],(string)$previous['version_name'],'<')){
                    $this->db->rollBack();return false;
                }
            }
            $stmt=$this->db->prepare('UPDATE smartdtm_app_releases SET status=\'published\',published_at=CURRENT_TIMESTAMP WHERE id=:id AND tenant_id=:tenant AND status=\'draft\'');
            $stmt->execute(['id'=>$id,'tenant'=>$tenant]);
            $this->db->commit();return $stmt->rowCount()===1;
        } catch(\Throwable $e) {if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }

    public function archive(int $tenant,int $id):bool {
        $stmt=$this->db->prepare('UPDATE smartdtm_app_releases SET status=\'archived\' WHERE id=:id AND tenant_id=:tenant AND status=\'published\'');
        $stmt->execute(['id'=>$id,'tenant'=>$tenant]);return $stmt->rowCount()===1;
    }

    public function rollback(int $tenant,int $id):bool {
        $this->db->beginTransaction();
        try {
            $this->lockTenant($tenant);
            $item=$this->lock($tenant,$id);
            if(!$item||$item['status']!=='archived'||$item['channel']!=='stable'){$this->db->rollBack();return false;}
            $stmt=$this->db->prepare('UPDATE smartdtm_app_releases SET status=\'archived\' WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND platform=:platform AND channel=\'stable\' AND status=\'published\'');
            $stmt->execute(['tenant'=>$tenant,'platform'=>$item['platform']]);
            $stmt=$this->db->prepare('UPDATE smartdtm_app_releases SET status=\'published\',published_at=CURRENT_TIMESTAMP WHERE id=:id AND tenant_id=:tenant');
            $stmt->execute(['id'=>$id,'tenant'=>$tenant]);
            $this->db->commit();return true;
        } catch(\Throwable $e) {if($this->db->inTransaction())$this->db->rollBack();throw $e;}
    }

    public function recordCompletedTransfer(int $tenant,int $id):void {
        $stmt=$this->db->prepare('UPDATE smartdtm_app_releases SET completed_transfers=completed_transfers+1 WHERE tenant_id=:tenant AND id=:id AND status=\'published\'');
        $stmt->execute(['tenant'=>$tenant,'id'=>$id]);
    }

    private function lock(int $tenant,int $id):?array {
        $driver=$this->db->getAttribute(PDO::ATTR_DRIVER_NAME);
        $sql='SELECT * FROM smartdtm_app_releases WHERE tenant_id=:tenant AND app_key=\'smartdtm\' AND id=:id LIMIT 1'.($driver==='mysql'?' FOR UPDATE':'');
        $stmt=$this->db->prepare($sql);$stmt->execute(['tenant'=>$tenant,'id'=>$id]);
        return $stmt->fetch(PDO::FETCH_ASSOC)?:null;
    }

    private function lockTenant(int $tenant):void {
        if($this->db->getAttribute(PDO::ATTR_DRIVER_NAME)!=='mysql')return;
        $stmt=$this->db->prepare('SELECT id FROM tenants WHERE id=:tenant FOR UPDATE');
        $stmt->execute(['tenant'=>$tenant]);
        if(!$stmt->fetchColumn())throw new \RuntimeException('TENANT_NOT_FOUND');
    }
}
