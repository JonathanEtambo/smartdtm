<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli')exit(1);
define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION','test');
$render=static function(string $name,array $data):string {
    extract($data,EXTR_SKIP);
    ob_start();
    try{require dirname(__DIR__).'/app/Views/public/'.$name.'.php';return (string)ob_get_clean();}
    catch(Throwable $e){ob_end_clean();throw $e;}
};
$video=['id'=>9,'title'=>'Vidéo test','short_description'=>'Description',
    'video_url'=>'https://smartdtm.test/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4',
    'thumbnail_url'=>null,'duration_seconds'=>30];
$page=$render('video',['video'=>$video]);
if(!str_contains($page,'Vidéo test')||!str_contains($page,'<video'))throw new RuntimeException('Public video view failed');
$page=$render('playlist',['playlist'=>['id'=>3,'title'=>'Playlist test','description'=>'Description'],
    'videos'=>[$video]]);
if(!str_contains($page,'Playlist test')||!str_contains($page,'<video'))throw new RuntimeException('Public playlist view failed');
$page=$render('share_landing',['video'=>$video,'shareCode'=>str_repeat('a',48)]);
if(!str_contains($page,'Vidéo test')||str_contains($page,$video['video_url']))throw new RuntimeException('Share landing exposed media');
echo "public_media_views: video, playlist and share landing render OK\n";
