<?php
declare(strict_types=1);
$config=require dirname(__DIR__).'/bootstrap/app.php';
$db=Chbp\Services\Database::connect($config);
$count=(new Chbp\Services\ChannelStreamingService($db,$config['streaming']))->expireStale();
fwrite(STDOUT,"Chaînes marquées hors ligne : {$count}\n");
