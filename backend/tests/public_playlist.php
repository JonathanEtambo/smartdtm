<?php
declare(strict_types=1);

define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION','test');

$playlist=['id'=>7,'title'=>'Chants du soir','description'=>'Vidéos de la communauté','thumbnail'=>null];
$videos=[['id'=>11,'title'=>'Vidéo originale','short_description'=>'Présentation','video_url'=>'/uploads/replays/1/demo.mp4','thumbnail_url'=>null,'duration_seconds'=>42]];
ob_start();require dirname(__DIR__).'/app/Views/public/playlist.php';$page=ob_get_clean();
foreach(['Vidéo originale','id="vod-player"','class="vod-track selected"','id="vod-mini-toggle"','Relire la vidéo','/assets/branding/smartdtm_logo.png'] as $expected){
    if(!str_contains($page,$expected))throw new RuntimeException('Playlist page missing '.$expected);
}
if(str_contains($page,'<video id="vod-player" autoplay'))throw new RuntimeException('Playlist starts playback automatically');
if(substr_count($page,'<video ')!==1)throw new RuntimeException('Playlist creates multiple video players');

$videos=[];
ob_start();require dirname(__DIR__).'/app/Views/public/playlist.php';$empty=ob_get_clean();
if(!str_contains($empty,'ne contient pas encore de vidéo prête à lire')||str_contains($empty,'id="vod-player"'))throw new RuntimeException('Empty playlist state failed');
echo "PASS public playlist player, source and empty state\n";
