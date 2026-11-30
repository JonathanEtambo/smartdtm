<?php
declare(strict_types=1);
// Read-only schema check for My DTM. Never prints credentials or member records.
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
$config = require dirname(__DIR__).'/bootstrap/app.php';
$result = [
    'database' => null,
    'church_tenant_id' => (int)($config['church_tenant_id'] ?? 0),
    'member_schema' => [],
];
try {
    $db = Chbp\Services\Database::connect($config);
    $result['database'] = (string)$db->query('SELECT DATABASE()')->fetchColumn();
    $required = [
        'smartdtm_members' => ['id','tenant_id','email','display_name','password_hash','status'],
        'smartdtm_member_tokens' => ['id','member_id','token_hash','expires_at','revoked_at'],
        'prayer_requests' => ['id','tenant_id','member_id','message'],
    ];
    $query = $db->prepare('SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=:table');
    foreach ($required as $table => $columns) {
        $query->execute(['table'=>$table]);
        $found = $query->fetchAll(PDO::FETCH_COLUMN);
        $missing = array_values(array_diff($columns,$found));
        $result['member_schema'][$table] = ['ok'=>$missing===[],'missing_columns'=>$missing];
    }
} catch (Throwable $e) {
    $result['error'] = $e instanceof PDOException ? ['sqlstate'=>(string)$e->getCode(),'driver_code'=>(int)($e->errorInfo[1]??0)] : ['type'=>get_debug_type($e)];
}
echo json_encode($result,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES).PHP_EOL;
exit(isset($result['error']) || in_array(false,array_column($result['member_schema'],'ok'),true) ? 1 : 0);
