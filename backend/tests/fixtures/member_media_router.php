<?php
declare(strict_types=1);
require dirname(__DIR__,2).'/bootstrap/autoload.php';
$_SERVER['REMOTE_ADDR']='test-'.(string)getenv('SMARTDTM_MEDIA_TEST_RUN_ID');
$root=getenv('SMARTDTM_MEDIA_TEST_ROOT');
if(!is_string($root)||$root==='')exit(1);
$db=new PDO('sqlite:'.$root.'/fixture.sqlite');
$db->setAttribute(PDO::ATTR_ERRMODE,PDO::ERRMODE_EXCEPTION);
$db->sqliteCreateFunction('UTC_TIMESTAMP',static fn():string=>gmdate('Y-m-d H:i:s'));
$path=(string)($_SERVER['REQUEST_URI']??'');
$controller=new Chbp\Controllers\MemberMediaController($db,['environment'=>'test','vod'=>[
    'secure_media'=>true,'protected_root'=>$root.'/protected','share_key'=>str_repeat('d',64),
]]);
if($path==='/api/v1/prayer-requests')(new Chbp\Controllers\ClientFeaturesController($db,['environment'=>'test']))->public($path,(string)($_SERVER['REQUEST_METHOD']??'GET'),1);
if(str_ends_with($path,'/guest-access'))$controller->guestAccess(1,1,(string)($_SERVER['REQUEST_METHOD']??'GET'));
$controller->media(1,1,str_ends_with($path,'/download'));
