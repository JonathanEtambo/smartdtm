<?php
declare(strict_types=1);
define('CHBP_BRAND_LOGO','/assets/branding/logo1.png');
define('CHBP_ASSET_VERSION','test');
$home=['configured'=>true,'church'=>['name'=>'Église test'],'contact'=>['email'=>'contact@example.test'],'announcements'=>[['title'=>'Annonce réelle','description'=>'Information','category'=>'Culte','image_url'=>null,'action_url'=>null]],'programs'=>[],'live'=>[],'upcoming_live'=>[],'replays'=>[],'playlists'=>[],'errors'=>[]];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$html=ob_get_clean();
if(!str_contains($html,'Église test')||!str_contains($html,'Annonce réelle')||str_contains($html,'Chaînes de télévision'))throw new RuntimeException('Single-church homepage failed');
$home=['configured'=>false,'church'=>[],'contact'=>[],'announcements'=>[],'programs'=>[],'live'=>[],'upcoming_live'=>[],'replays'=>[],'playlists'=>[],'errors'=>[]];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$empty=ob_get_clean();
if(!str_contains($empty,'Configuration de l&#039;église requise')&&!str_contains($empty,"Configuration de l'église requise"))throw new RuntimeException('Missing church configuration not visible');
if(str_contains($empty,'Annonce réelle'))throw new RuntimeException('Content leaked without church configuration');
echo "PASS single-church public homepage and missing configuration state\n";
