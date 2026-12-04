<?php
declare(strict_types=1);

require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Middleware\Permission;
use Chbp\Repositories\AppReleaseRepository;
use Chbp\Services\AppReleaseStorage;

function check(bool $condition,string $label):void {
    if(!$condition)throw new RuntimeException('FAILED: '.$label);
    echo 'PASS '.$label.PHP_EOL;
}

$db=new PDO('sqlite::memory:');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->exec("CREATE TABLE smartdtm_app_releases (id INTEGER PRIMARY KEY AUTOINCREMENT, tenant_id INTEGER, app_key TEXT, platform TEXT, version_name TEXT, build_number INTEGER, channel TEXT, release_notes TEXT, minimum_os_version TEXT, file_name TEXT, storage_key TEXT, file_size INTEGER, sha256 TEXT, status TEXT, created_by INTEGER, completed_transfers INTEGER DEFAULT 0, published_at TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP)");
$repo=new AppReleaseRepository($db);
$item=static fn(string $platform,string $version,int $build,string $channel='stable'):array=>[
    'platform'=>$platform,'version_name'=>$version,'build_number'=>$build,'channel'=>$channel,
    'release_notes'=>'Version de test locale','minimum_os_version'=>null,'file_name'=>'test.apk',
    'storage_key'=>str_repeat('a',64).'.apk','file_size'=>1234567,'sha256'=>str_repeat('b',64),'created_by'=>1,
];

$old=$repo->create(1,$item('android','1.0.0',1));
check($repo->latest(1,'android')===null,'brouillon invisible');
check($repo->publish(1,$old),'publication initiale');
check((int)$repo->latest(1,'android')['id']===$old,'dernière version publiée');
$new=$repo->create(1,$item('android','1.1.0',3));
check($repo->publish(1,$new),'publication version supérieure');
check((int)$repo->latest(1,'android')['id']===$new,'dernière version mise à jour');
check($repo->archive(1,$new),'archivage sans suppression');
check($repo->rollback(1,$new),'retour arrière explicite');
$outdated=$repo->create(1,$item('android','1.0.5',4));
check(!$repo->publish(1,$outdated),'version sémantique inférieure bloquée');
$olderBuild=$repo->create(1,$item('android','1.2.0',2));
check(!$repo->publish(1,$olderBuild),'numéro de build ancien bloqué');
$windows=$repo->create(1,$item('windows','1.0.0',1));
check($repo->publish(1,$windows),'plateformes indépendantes');
check($repo->find(2,$windows)===null,'isolation des locataires');
check(count($repo->history(1))===2,'historique publié seulement');

$_SESSION['user']=['role'=>'viewer'];
check(!Permission::allows('app_releases.manage'),'lecteur refusé');
$_SESSION['user']['role']='editor';
check(!Permission::allows('app_releases.manage'),'éditeur refusé');
$_SESSION['user']['role']='tenant_admin';
check(Permission::allows('app_releases.manage'),'administrateur autorisé');

$root=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-releases-'.bin2hex(random_bytes(5));
mkdir($root,0700);
$storage=new AppReleaseStorage($root.DIRECTORY_SEPARATOR.'private',$root.DIRECTORY_SEPARATOR.'staging',dirname(__DIR__).DIRECTORY_SEPARATOR.'public');
try {
    $storage->staged('../invalid.apk','android',700000000);
    throw new RuntimeException('FAILED: traversée acceptée');
}catch(InvalidArgumentException){echo 'PASS traversée SFTP rejetée'.PHP_EOL;}
try {
    $storage->staged('installer.exe','android',700000000);
    throw new RuntimeException('FAILED: extension croisée acceptée');
}catch(InvalidArgumentException){echo 'PASS extension croisée rejetée'.PHP_EOL;}

$apk=getenv('SMARTDTM_TEST_APK');
if(is_string($apk)&&is_file($apk)){
    $validation=new ReflectionMethod($storage,'validate');
    $validation->invoke($storage,$apk,'android',filesize($apk));
    echo 'PASS structure APK réel'.PHP_EOL;
}
$installer=getenv('SMARTDTM_TEST_INSTALLER');
if(is_string($installer)&&is_file($installer)){
    $validation=new ReflectionMethod($storage,'validate');
    $validation->invoke($storage,$installer,'windows',filesize($installer));
    echo 'PASS structure installateur Inno Setup réel'.PHP_EOL;
    mkdir($root.DIRECTORY_SEPARATOR.'staging',0700);
    $staged=$root.DIRECTORY_SEPARATOR.'staging'.DIRECTORY_SEPARATOR.'SmartDTM-test.exe';
    check(copy($installer,$staged),'copie fixture installateur');
    $stored=$storage->staged('SmartDTM-test.exe','windows',700000000);
    check($stored['file_size']===filesize($installer)&&hash_equals(hash_file('sha256',$installer),$stored['sha256']),'import SFTP durable et SHA-256');
    check(is_file($storage->path($stored['storage_key']))&&!is_file($staged),'fichier déplacé vers stockage privé');
    $storage->discard($stored['storage_key']);
}
rmdir($root.DIRECTORY_SEPARATOR.'staging');
if(is_dir($root.DIRECTORY_SEPARATOR.'private'))rmdir($root.DIRECTORY_SEPARATOR.'private');
rmdir($root);
echo 'OK'.PHP_EOL;
