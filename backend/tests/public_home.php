<?php
declare(strict_types=1);
define('CHBP_BRAND_LOGO','/assets/branding/logo1.png');
define('CHBP_ASSET_VERSION','test');
$home=['configured'=>true,'church'=>['name'=>'Église test'],'contact'=>['email'=>'contact@example.test'],'announcements'=>[['title'=>'Annonce réelle','description'=>'Information','category'=>'Culte','image_url'=>null,'action_url'=>null]],'programs'=>[],'live'=>[],'upcoming_live'=>[],'replays'=>[],'playlists'=>[],'errors'=>[]];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$html=ob_get_clean();
if(!str_contains($html,'Église test')||!str_contains($html,'Annonce réelle')||!str_contains($html,'data-carousel')||!str_contains($html,'hero-scene')||!str_contains($html,'https://whatsapp.com/channel/0029Vb6yPB3DZ4LgSBgg7H1h')||!str_contains($html,'/assets/bootstrap-social/youtube.svg')||str_contains($html,'Chaînes de télévision'))throw new RuntimeException('Single-church homepage failed');
$home['contact']=['address'=>'Adresse officielle','email'=>'contact@example.test'];
$home['announcements']=[['title'=>'Annonce réelle','description'=>'Information','category'=>'Culte','image_url'=>'javascript:bad','action_url'=>'javascript:bad']];
$home['playlists']=[['id'=>2,'title'=>'Vide','video_count'=>0],['id'=>3,'title'=>'Disponible','video_count'=>2]];
$home['replays']=[['id'=>8,'title'=>'Vidéo originale','thumbnail_url'=>'/uploads/replays/1/cover.webp','video_url'=>'/uploads/replays/1/original.mp4','share_url'=>'https://live.fermekilo6.com/v/code-test']];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$secure=ob_get_clean();
if(str_contains($secure,'javascript:bad')||str_contains($secure,'/uploads/replays/1/original.mp4')||!str_contains($secure,'https://live.fermekilo6.com/v/code-test')||str_contains($secure,'>Vide<')||!str_contains($secure,'Disponible')||!str_contains($secure,'Adresse officielle')||str_contains($secure,'Avenue Djolu'))throw new RuntimeException('Public homepage media or editorial filtering failed');
$home=['configured'=>false,'church'=>[],'contact'=>[],'announcements'=>[],'programs'=>[],'live'=>[],'upcoming_live'=>[],'replays'=>[],'playlists'=>[],'errors'=>[]];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$empty=ob_get_clean();
if(!str_contains($empty,'Configuration de l&#039;église requise')&&!str_contains($empty,"Configuration de l'église requise"))throw new RuntimeException('Missing church configuration not visible');
if(str_contains($empty,'Annonce réelle'))throw new RuntimeException('Content leaked without church configuration');
echo "PASS single-church public homepage and missing configuration state\n";
