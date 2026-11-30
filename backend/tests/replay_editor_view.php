<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli')exit(1);
require dirname(__DIR__).'/bootstrap/autoload.php';
define('CHBP_BRAND_LOGO','/assets/branding/smartdtm_logo.png');
define('CHBP_ASSET_VERSION','test');
$_SERVER['REQUEST_URI']='/admin/replays/9/edit';
$_SESSION=['user'=>['id'=>1,'tenant_id'=>1,'role'=>'tenant_admin','email'=>'admin@example.test']];
$item=['id'=>9,'slug'=>'bisengo-8','title'=>'BISENGO 8','description'=>'Une prédication à découvrir.','presenter'=>'Église DTM',
    'status'=>'published','encoding_status'=>'ready','thumbnail'=>null,'video_url'=>'/uploads/replays/1/2026/11/'.str_repeat('a',40).'.mp4',
    'original_language'=>'fr','duration_seconds'=>300,'download_allowed'=>false,'published_at'=>'2026-11-28 10:23:00','available_until'=>null];
$errors=[];$playlists=[['id'=>3,'title'=>'Culte dominical','status'=>'published'],['id'=>4,'title'=>'Enseignements','status'=>'draft']];
$selectedPlaylists=[3];$thumbnailUrl=null;$videoPreviewUrl=null;$siteUrl='https://live.fermekilo6.com';
ob_start();require dirname(__DIR__).'/app/Views/admin/replays/edit.php';$html=(string)ob_get_clean();
foreach(['Modifier la vidéo','name="title"','name="description"','name="thumbnail_file"','name="status"','name="playlist_ids[]"','BISENGO 8','Culte dominical'] as $expected){
    if(!str_contains($html,$expected))throw new RuntimeException('Missing editor element: '.$expected);
}
if(str_contains($html,'name="video_url"')||str_contains($html,'name="video_type"'))throw new RuntimeException('Media source became editable');
if(isset($argv[1])&&$argv[1]==='--html'){
    $base=dirname(__DIR__).'/public/assets/';
    $html=str_replace('<link rel="stylesheet" href="/assets/admin.css?v=test">','<style>'.file_get_contents($base.'admin.css').'</style>',$html);
    $html=str_replace('<link rel="stylesheet" href="/assets/replay-editor.css?v=test">','<style>'.file_get_contents($base.'replay-editor.css').'</style>',$html);
    $html=str_replace(CHBP_BRAND_LOGO,'file:///'.str_replace('\\','/',dirname(__DIR__).'/public/assets/branding/smartdtm_logo.png'),$html);
    echo $html;
}else echo "replay_editor_view: expected fields and immutable media source OK\n";
