<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';

use Chbp\Services\DirectMp4Publisher;
use Chbp\Services\Mp4Inspector;

$fixture=dirname(__DIR__,2).'/assets/videos/chbp_intro.mp4';
if(!is_file($fixture))throw new RuntimeException('Local MP4 fixture missing');
$root=sys_get_temp_dir().'/smartdtm-direct-mp4-'.bin2hex(random_bytes(8));
$private=$root.'/private';$public=$root.'/public';$key='1/2026/11/'.str_repeat('a',40).'.mp4';
mkdir($private.'/1/2026/11',0700,true);mkdir($public,0755,true);
try {
    $source=$private.'/'.$key;
    if(!copy($fixture,$source))throw new RuntimeException('Fixture copy failed');
    $publisher=new DirectMp4Publisher($private,$public);
    $first=$publisher->publish(1,$key,filesize($fixture));
    $target=$public.$first['url'];
    if(!is_file($target)||filesize($target)!==filesize($fixture)||hash_file('sha256',$target)!==hash_file('sha256',$source))throw new RuntimeException('Published copy mismatch');
    $second=$publisher->publish(1,$key,filesize($fixture));
    if($second!==$first)throw new RuntimeException('Direct publish is not idempotent');
    $truncated=$private.'/1/2026/11/'.str_repeat('b',40).'.mp4';
    file_put_contents($truncated,substr((string)file_get_contents($fixture),0,200));
    try{$publisher->publish(1,'1/2026/11/'.str_repeat('b',40).'.mp4',200);throw new RuntimeException('Truncated MP4 accepted');}
    catch(RuntimeException $e){if($e->getMessage()==='Truncated MP4 accepted')throw $e;}
    if(is_file($public.'/uploads/replays/1/2026/11/'.str_repeat('b',40).'.mp4'))throw new RuntimeException('Corrupt MP4 published');
    $wrongCodec=$private.'/1/2026/11/'.str_repeat('c',40).'.mp4';copy($fixture,$wrongCodec);
    $sampleEntry=strpos((string)file_get_contents($wrongCodec),'avc1',32);
    if($sampleEntry===false)throw new RuntimeException('Fixture has no video sample entry');
    $handle=fopen($wrongCodec,'r+b');fseek($handle,$sampleEntry);fwrite($handle,'hvc1');fclose($handle);
    try{$publisher->publish(1,'1/2026/11/'.str_repeat('c',40).'.mp4',filesize($wrongCodec));throw new RuntimeException('Unsupported video codec accepted');}
    catch(RuntimeException $e){if($e->getMessage()==='Unsupported video codec accepted')throw $e;}
    if(is_file($public.'/uploads/replays/1/2026/11/'.str_repeat('c',40).'.mp4'))throw new RuntimeException('Unsupported codec published');
    $media=(new Mp4Inspector())->inspect($fixture);
    if($media['video']!=='avc1'||$media['audio']!=='mp4a')throw new RuntimeException('Codec declaration not recognized');
    echo "direct_mp4: valid copy, checksum, idempotency, truncated and codec rejection OK\n";
}finally{
    foreach([$public.'/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4',$private.'/1/2026/11/'.str_repeat('b',40).'.mp4',$private.'/1/2026/11/'.str_repeat('c',40).'.mp4',$private.'/'.$key] as $path)if(is_file($path))unlink($path);
    foreach([$public.'/uploads/replays/1/2026/11',$public.'/uploads/replays/1/2026',$public.'/uploads/replays/1',$public.'/uploads/replays',$public.'/uploads',$public,$private.'/1/2026/11',$private.'/1/2026',$private.'/1',$private,$root] as $dir)if(is_dir($dir))rmdir($dir);
}
