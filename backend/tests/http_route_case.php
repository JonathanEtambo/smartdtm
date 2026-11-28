<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'||!in_array(count($argv),[3,4],true))exit(2);
$_SERVER['REQUEST_METHOD']='GET';
$_SERVER['REQUEST_URI']=$argv[2];
$_SERVER['HTTP_HOST']='smartdtm.test';
$_SERVER['HTTPS']='on';
parse_str((string)(parse_url($argv[2],PHP_URL_QUERY)??''),$_GET);
putenv('DB_DSN=sqlite:'.$argv[1]);
putenv('SUPPORTED_LANGUAGES=fr, en');
putenv('DEFAULT_LANGUAGE=fr');
putenv('APP_ENV=testing');
putenv('SMARTDTM_CHURCH_TENANT_ID='.($argv[3]??'1'));
require dirname(__DIR__).'/public/index.php';
