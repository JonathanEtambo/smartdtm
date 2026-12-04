<?php
declare(strict_types=1);
require dirname(__DIR__,2).'/bootstrap/autoload.php';

use Chbp\Services\AppReleaseChunkUpload;
use Chbp\Services\AppReleaseStorage;

$root=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-release-chunk-http-fixture';
$storage=new AppReleaseStorage($root.DIRECTORY_SEPARATOR.'private',$root.DIRECTORY_SEPARATOR.'staging',dirname(__DIR__,2).DIRECTORY_SEPARATOR.'public');
$metadata=['platform'=>'android','version_name'=>'1.0.1','build_number'=>2,'channel'=>'stable','release_notes'=>'Transfert HTTP local','minimum_os_version'=>null];
header('Content-Type: application/json');
try {
    $result=(new AppReleaseChunkUpload($root.DIRECTORY_SEPARATOR.'staging',$storage))->append($_FILES['chunk']??[],$_POST,$metadata,1,1,700*1048576);
    echo json_encode(['success'=>true,'data'=>$result]);
}catch(Throwable $e){http_response_code(422);echo json_encode(['success'=>false,'code'=>$e->getMessage()]);}
