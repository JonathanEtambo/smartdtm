<?php
declare(strict_types=1);
require_once dirname(__DIR__).'/bootstrap/autoload.php';
define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION','test');
$_SESSION['user']=['id'=>1,'email'=>'admin@example.test','role'=>'tenant_admin','tenant_id'=>1];
$_SERVER['REQUEST_URI']='/admin/vod-playlists';

$playlists=[['id'=>7,'title'=>'Enseignements','description'=>'Vidéos originales','thumbnail'=>null,'status'=>'published','readable_count'=>1,'associated_count'=>1]];
$item=null;$selected=[];
ob_start();require dirname(__DIR__).'/app/Views/admin/replays/playlists.php';$indexHtml=ob_get_clean();
foreach(['id="open-playlist-dialog"','<dialog class="vod-admin-dialog"','Créer la playlist','/admin/vod-playlists/7'] as $expected)if(!str_contains($indexHtml,$expected))throw new RuntimeException('Playlist index missing '.$expected);
if(str_contains($indexHtml,'id="playlist-form"'))throw new RuntimeException('Creation form is still inline');

$item=['id'=>7,'title'=>'Enseignements','description'=>'Vidéos originales','thumbnail'=>null,'status'=>'published','display_order'=>1];
$selected=[['replay_id'=>11,'display_order'=>2]];
ob_start();require dirname(__DIR__).'/app/Views/admin/replays/playlists.php';$editHtml=ob_get_clean();
if(!str_contains($editHtml,'name="replay_ids[]" value="11"')||!str_contains($editHtml,'Enregistrer les modifications'))throw new RuntimeException('Editing would lose linked videos');

$playlist=$item;$items=[['replay_id'=>11,'title'=>'Vidéo prête','thumbnail'=>null,'video_url'=>'/uploads/replays/1/ready.mp4','readable'=>true,'readiness_reason'=>'Prête'],['replay_id'=>12,'title'=>'Vidéo en attente','thumbnail'=>null,'video_url'=>null,'readable'=>false,'readiness_reason'=>'En attente du traitement']];$available=[['id'=>13,'title'=>'Autre vidéo','status'=>'processing','encoding_status'=>'pending']];
ob_start();require dirname(__DIR__).'/app/Views/admin/replays/playlist_detail.php';$detailHtml=ob_get_clean();
foreach(['id="admin-vod-player"','data-src="/uploads/replays/1/ready.mp4"','id="add-video-dialog"','/videos/11/remove','/videos/11/move','Retirer','Autre vidéo'] as $expected)if(!str_contains($detailHtml,$expected))throw new RuntimeException('Playlist detail missing '.$expected);
if(str_contains($detailHtml,'<video id="admin-vod-player" autoplay'))throw new RuntimeException('Admin video autoplays');
if(($argv[1]??'')==='--detail-html'){echo $detailHtml;exit(0);}
if(($argv[1]??'')==='--scripts'){
    foreach([$indexHtml,$editHtml,$detailHtml] as $page){preg_match_all('#<script>(.*?)</script>#s',$page,$matches);foreach($matches[1] as $script)echo $script,"\n";}
    exit(0);
}
echo "PASS playlist modal, linked-video preservation and admin player controls\n";
