<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';
$db=Chbp\Services\Database::connect($config);
$count=(new Chbp\Services\LiveViewerService($db))->cleanup();
echo "Sessions spectateurs expirées : {$count}\n";
