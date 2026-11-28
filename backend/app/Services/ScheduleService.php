<?php
declare(strict_types=1);
namespace Chbp\Services;
use PDO;

final class ScheduleService {
    public function __construct(private PDO $db) {}
    public function hasConflict(int $tenantId,int $channelId,string $start,string $end,?int $except=null): bool {
        $sql='SELECT COUNT(*) FROM programs WHERE tenant_id=:tenant AND channel_id=:channel AND deleted_at IS NULL AND status IN ("scheduled","live","published") AND start_at < :end AND end_at > :start';
        $args=['tenant'=>$tenantId,'channel'=>$channelId,'start'=>$start,'end'=>$end];
        if ($except) { $sql.=' AND id<>:except'; $args['except']=$except; }
        $stmt=$this->db->prepare($sql); $stmt->execute($args); return (int)$stmt->fetchColumn()>0;
    }
    public function currentAndNext(int $tenantId,int $channelId,?\DateTimeImmutable $now=null): array {
        $now ??= new \DateTimeImmutable('now'); $value=$now->format('Y-m-d H:i:s');
        $current=$this->one('SELECT * FROM programs WHERE tenant_id=:tenant AND channel_id=:channel AND status IN ("scheduled","live","published") AND start_at<=:now_start AND end_at>:now_end ORDER BY start_at DESC LIMIT 1',$tenantId,$channelId,$value,true);
        $next=$this->one('SELECT * FROM programs WHERE tenant_id=:tenant AND channel_id=:channel AND status IN ("scheduled","live","published") AND start_at>:now ORDER BY start_at ASC LIMIT 1',$tenantId,$channelId,$value);
        return ['current_program'=>$current,'next_program'=>$next];
    }
    private function one(string $sql,int $tenant,int $channel,string $now,bool $range=false): ?array { $stmt=$this->db->prepare($sql);$args=['tenant'=>$tenant,'channel'=>$channel];if($range){$args['now_start']=$now;$args['now_end']=$now;}else{$args['now']=$now;}$stmt->execute($args);return $stmt->fetch()?:null; }
}
