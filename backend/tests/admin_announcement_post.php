<?php
declare(strict_types=1);

if (($argv[1] ?? '') === '--post') {
    putenv('DB_DSN=sqlite:'.($argv[2] ?? ''));
    putenv('APP_ENV=testing');
    putenv('SMARTDTM_CHURCH_TENANT_ID=1');
    $_SERVER['REQUEST_METHOD'] = 'POST';
    $_SERVER['REQUEST_URI'] = '/admin/client/announcements';
    $_SERVER['HTTP_HOST'] = 'smartdtm.test';
    $_SERVER['HTTPS'] = 'on';
    $_SESSION['user'] = ['id'=>1, 'tenant_id'=>1, 'role'=>'tenant_admin'];
    $_SESSION['_csrf'] = 'test-csrf';
    $_POST = [
        '_csrf'=>'test-csrf', 'title'=>'Annonce de test',
        'description'=>'Texte de test', 'category'=>'Information',
        'starts_at'=>gmdate('Y-m-d\TH:i', time()-60),
        'ends_at'=>'', 'status'=>'published', 'display_order'=>'0',
    ];
    require dirname(__DIR__).'/public/index.php';
    exit;
}

if (!extension_loaded('pdo_sqlite') || !function_exists('proc_open')) {
    echo "SKIP SQLite or proc_open unavailable\n";
    exit;
}
$path = tempnam(sys_get_temp_dir(), 'smartdtm-announcement-');
if ($path === false) throw new RuntimeException('TEMP_FILE_FAILED');
try {
    $db = new PDO('sqlite:'.$path);
    $db->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);
    $db->exec('CREATE TABLE users(id INTEGER PRIMARY KEY,tenant_id INTEGER,role TEXT,status TEXT);
        INSERT INTO users VALUES(1,1,"tenant_admin","active");
        CREATE TABLE announcements(id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,title TEXT,description TEXT,category TEXT,image_url TEXT,action_url TEXT,starts_at TEXT,ends_at TEXT,display_order INTEGER,status TEXT,content_type TEXT DEFAULT "announcement");
        CREATE TABLE audit_logs(tenant_id INTEGER,user_id INTEGER,action TEXT,entity_type TEXT,entity_id INTEGER,old_values TEXT,new_values TEXT,ip_address TEXT,user_agent TEXT);');
    $pipes=[];
    $process=proc_open([PHP_BINARY,__FILE__,'--post',$path],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes,null,null,['bypass_shell'=>true]);
    if (!is_resource($process)) throw new RuntimeException('TEST_PROCESS_FAILED');
    fclose($pipes[0]);
    $body=stream_get_contents($pipes[1]);fclose($pipes[1]);
    $errors=stream_get_contents($pipes[2]);fclose($pipes[2]);
    $exit=proc_close($process);
    $row=$db->query('SELECT title,status,tenant_id FROM announcements LIMIT 1')->fetch(PDO::FETCH_ASSOC);
    if ($exit!==0 || $body!=='' || $row===false || $row['title']!=='Annonce de test' || $row['status']!=='published' || (int)$row['tenant_id']!==1) {
        throw new RuntimeException('ANNOUNCEMENT_POST_FAILED: '.substr((string)$errors,0,300));
    }
    echo "PASS authorized announcement POST publishes through PHP route\n";
} finally {
    unset($db);
    unlink($path);
}
