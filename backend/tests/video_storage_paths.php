<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Services\VideoStoragePaths;

$base=sys_get_temp_dir().DIRECTORY_SEPARATOR.'smartdtm-paths-'.bin2hex(random_bytes(8));
$private=$base.DIRECTORY_SEPARATOR.'private';
$public=$base.DIRECTORY_SEPARATOR.'public';
try {
    VideoStoragePaths::assertSafe($private,$public);
    $original=VideoStoragePaths::ensureDirectory($private,['12','2026','11'],0700);
    $output=VideoStoragePaths::ensureDirectory($public,['uploads','replays','12','2026','11']);
    $thumbnail=VideoStoragePaths::ensureDirectory($public,['uploads','replays','thumbnails','12']);
    foreach([$original,$output,$thumbnail] as $path){
        if(!is_dir($path)||!is_writable($path))throw new RuntimeException('Directory was not created writable');
    }
    $fixture=$original.DIRECTORY_SEPARATOR.'test.mp4';
    file_put_contents($fixture,'test');
    if(VideoStoragePaths::existingFile($private,$fixture)!==realpath($fixture))throw new RuntimeException('Contained file was rejected');
    try{VideoStoragePaths::existingFile($public,$fixture);throw new RuntimeException('Outside file was accepted');}
    catch(RuntimeException $e){if($e->getMessage()==='Outside file was accepted')throw $e;}
    try{VideoStoragePaths::ensureDirectory($private,['..','outside']);throw new RuntimeException('Traversal was accepted');}
    catch(InvalidArgumentException){}
    try{VideoStoragePaths::ensureDirectory('relative/root',['12']);throw new RuntimeException('Relative root was accepted');}
    catch(InvalidArgumentException){}
    try{VideoStoragePaths::assertSafe($public.DIRECTORY_SEPARATOR.'uploads',$public);throw new RuntimeException('Private root under public was accepted');}
    catch(InvalidArgumentException){}
    echo "PASS video storage roots, recursive folders and traversal rejection\n";
} finally {
    if(isset($fixture)&&is_file($fixture))unlink($fixture);
    foreach([$thumbnail??null,$output??null,$original??null] as $path){if(is_string($path)&&is_dir($path))rmdir($path);}
    foreach([
        $public.DIRECTORY_SEPARATOR.'uploads'.DIRECTORY_SEPARATOR.'replays'.DIRECTORY_SEPARATOR.'thumbnails',
        $public.DIRECTORY_SEPARATOR.'uploads'.DIRECTORY_SEPARATOR.'replays'.DIRECTORY_SEPARATOR.'12'.DIRECTORY_SEPARATOR.'2026',
        $public.DIRECTORY_SEPARATOR.'uploads'.DIRECTORY_SEPARATOR.'replays'.DIRECTORY_SEPARATOR.'12',
        $public.DIRECTORY_SEPARATOR.'uploads'.DIRECTORY_SEPARATOR.'replays',
        $public.DIRECTORY_SEPARATOR.'uploads', $public, $private.DIRECTORY_SEPARATOR.'12'.DIRECTORY_SEPARATOR.'2026',
        $private.DIRECTORY_SEPARATOR.'12', $private, $base,
    ] as $path){if(is_dir($path))rmdir($path);}
}
