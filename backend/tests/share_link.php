<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
$share=new Chbp\Services\ShareLinkService(bin2hex(random_bytes(32)));
$code=$share->encode(1,8);
$bad=($code[0]==='A'?'B':'A').substr($code,1);
if($share->decode(1,$code)!==8||$share->decode(2,$code)!==null||$share->decode(1,$bad)!==null)throw new RuntimeException('Share pointer validation failed');
$_ENV['SMARTDTM_SECURE_MEDIA']='false';
$_ENV['SMARTDTM_SHARE_KEY']=str_repeat('a',64);
$_ENV['SMARTDTM_VOD_SITE_URL']='https://live.fermekilo6.com';
$repository=new Chbp\Repositories\ContentRepository(new PDO('sqlite::memory:'));
$method=new ReflectionMethod($repository,'mediaUrls');
$row=$method->invoke($repository,['id'=>8,'tenant_id'=>1,'video_url'=>'/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4']);
$url=$row['share_url']??null;
if(!is_string($url)||!preg_match('#^https://live\.fermekilo6\.com/v/([A-Za-z0-9_-]{48})$#D',$url,$match)
    ||(new Chbp\Services\ShareLinkService(str_repeat('a',64)))->decode(1,$match[1])!==8)
    throw new RuntimeException('Public-mode share pointer missing');
echo "share_link: opaque pointer, tenant binding and tamper rejection OK\n";
