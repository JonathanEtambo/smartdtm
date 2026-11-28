<?php
declare(strict_types=1);
// Local-only multipart smoke fixture; serve this file with PHP's built-in server.
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Services\UploadService;
use Chbp\Services\VideoStoragePaths;

header('Content-Type: application/json; charset=utf-8');
if(PHP_SAPI!=='cli-server'||($_SERVER['REMOTE_ADDR']??'')!=='127.0.0.1'||($_SERVER['REQUEST_METHOD']??'')!=='POST'){
    http_response_code(404);echo json_encode(['error'=>'TEST_ONLY']);exit;
}
$root=(string)getenv('SMARTDTM_UPLOAD_TEST_ROOT');
if($root===''||!str_contains(str_replace('\\','/',$root),'/smartdtm-upload-http-')){
    http_response_code(500);echo json_encode(['error'=>'TEST_ROOT_REQUIRED']);exit;
}
try{
    $image=isset($_FILES['image_file']);
    $file=$_FILES[$image?'image_file':'video_file']??['error'=>UPLOAD_ERR_NO_FILE];
    $temporary=(string)($file['tmp_name']??'');
    $destination=$image?$root.'/thumbnails':$root;
    $key=$image?(new UploadService())->image($file,1,$destination,5):(new UploadService())->sourceVideo($file,1,$destination,50);
    $path=VideoStoragePaths::existingFile($destination,rtrim($destination,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$key));
    $bytes=filesize($path);
    if($bytes===false||$bytes!==(int)$file['size'])throw new RuntimeException('UPLOAD_INTEGRITY_FAILED');
    http_response_code(201);
    echo json_encode(['stored'=>true,'kind'=>$image?'image':'video','key'=>$key,'bytes'=>$bytes,'php_tmp_dir'=>dirname($temporary),'storage_root'=>$destination],JSON_UNESCAPED_SLASHES);
}catch(Throwable $e){
    http_response_code(422);
    echo json_encode(['stored'=>false,'reason'=>$e->getMessage()]);
}
