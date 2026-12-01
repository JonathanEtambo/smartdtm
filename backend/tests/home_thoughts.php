<?php
declare(strict_types=1);
defined('CHBP_BRAND_LOGO')||define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo_2026.png');
defined('CHBP_ASSET_VERSION')||define('CHBP_ASSET_VERSION','test');
$home=['configured'=>true,'church'=>['name'=>'Église DTM'],'contact'=>[],
 'thoughts'=>[['title'=>'Test','description'=>'Texte de test','content_type'=>'thought_day','scripture_reference'=>'Jean 1:1','image_url'=>null,'author_name'=>'Pasteur Test','author_photo_url'=>null,'starts_at'=>'2026-12-01 10:00:00','ends_at'=>'2026-12-01 23:00:00']]];
ob_start();require dirname(__DIR__).'/app/Views/public/home.php';$html=ob_get_clean();
if(!str_contains($html,"Bienvenue à l'église DTM")||!str_contains($html,'Un lieu pour <em>prier,</em> <br>grandir et partager.')||!str_contains($html,'Pensées du jour et de la semaine')||!str_contains($html,'Pasteur Test'))throw new RuntimeException('Home rendering failed');
echo "home_thoughts: exact hero and real thought rendering OK\n";
