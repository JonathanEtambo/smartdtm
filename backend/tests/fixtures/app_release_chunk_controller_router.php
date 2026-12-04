<?php
declare(strict_types=1);
require dirname(__DIR__,2).'/bootstrap/autoload.php';

use Chbp\Controllers\Admin\AppReleaseController;
use Chbp\Services\AuditService;

$_SESSION=['_csrf'=>str_repeat('a',64),'user'=>['id'=>1,'tenant_id'=>1,'role'=>'tenant_admin']];
$root=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-release-controller-http-fixture';
if(!is_dir($root))mkdir($root,0700);
$db=new PDO('sqlite:'.$root.DIRECTORY_SEPARATOR.'test.sqlite');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec('CREATE TABLE IF NOT EXISTS smartdtm_app_releases (id INTEGER PRIMARY KEY AUTOINCREMENT,tenant_id INTEGER,app_key TEXT,platform TEXT,version_name TEXT,build_number INTEGER,channel TEXT,release_notes TEXT,minimum_os_version TEXT,file_name TEXT,storage_key TEXT,file_size INTEGER,sha256 TEXT,status TEXT,created_by INTEGER,completed_transfers INTEGER DEFAULT 0,published_at TEXT,created_at TEXT DEFAULT CURRENT_TIMESTAMP)');
$db->exec('CREATE TABLE IF NOT EXISTS audit_logs (tenant_id INTEGER,user_id INTEGER,action TEXT,entity_type TEXT,entity_id INTEGER,old_values TEXT,new_values TEXT,ip_address TEXT,user_agent TEXT)');
if(($_SERVER['REQUEST_URI']??'')==='/count'){header('Content-Type: application/json');echo json_encode(['rows'=>(int)$db->query('SELECT COUNT(*) FROM smartdtm_app_releases')->fetchColumn(),'audits'=>(int)$db->query('SELECT COUNT(*) FROM audit_logs')->fetchColumn()]);exit;}
$config=['app_releases'=>['private_root'=>$root.DIRECTORY_SEPARATOR.'private','staging_root'=>$root.DIRECTORY_SEPARATOR.'staging','public_root'=>dirname(__DIR__,2).DIRECTORY_SEPARATOR.'public','max_bytes'=>700*1048576]];
(new AppReleaseController($db,$config,new AuditService($db)))->chunk();
