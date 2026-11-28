<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';$required=['APP_ENV','APP_DEBUG','APP_URL','APP_TIMEZONE','DB_HOST','DB_PORT','DB_DATABASE','DB_USERNAME','DB_PASSWORD','BROADCASTER_HEARTBEAT_TOKEN'];$failed=0;
foreach($required as $key){$present=array_key_exists($key,$_ENV)||array_key_exists($key,$_SERVER)||(function_exists('getenv')&&getenv($key)!==false);echo($present?'OK  ':'FAIL')." {$key} défini\n";if(!$present)$failed++;}
$expectations=['APP_ENV production'=>$config['environment']==='production','APP_DEBUG false'=>$config['debug']===false,'APP_URL HTTPS'=>str_starts_with($config['url'],'https://'),'Fuseau Africa/Kinshasa'=>$config['timezone']==='Africa/Kinshasa','Token heartbeat non générique'=>strlen($config['streaming']['heartbeat_token'])>=32&&!str_contains($config['streaming']['heartbeat_token'],'CHANGE_ME'),'storage writable'=>is_writable(dirname(__DIR__).'/storage')];
foreach($expectations as $label=>$ok){echo($ok?'OK  ':'FAIL')." {$label}\n";if(!$ok)$failed++;}
foreach(['pdo_mysql','mbstring','fileinfo','openssl'] as $extension){$ok=extension_loaded($extension);echo($ok?'OK  ':'FAIL')." extension {$extension}\n";if(!$ok)$failed++;}
try{Chbp\Services\Database::connect($config)->query('SELECT 1');echo "OK   Connexion MySQL\n";}catch(Throwable){echo "FAIL Connexion MySQL\n";$failed++;}
echo $failed?"PREFLIGHT_FAILED: {$failed} problème(s).\n":"PREFLIGHT_OK\n";exit($failed?1:0);
