<?php
declare(strict_types=1);
require dirname(__DIR__).'/bootstrap/autoload.php';
use Chbp\Support\SessionScope;
foreach(['/','/api/v1/health','/api/v1/replays?language=fr','/api/v1/channels','/api/youtube/live'] as $uri){
    if(SessionScope::needsSession($uri))throw new RuntimeException("Public URI unexpectedly starts an admin session: $uri");
}
foreach(['/admin','/admin/login','/admin/youtube'] as $uri){
    if(!SessionScope::needsSession($uri))throw new RuntimeException("Admin URI lacks session: $uri");
}
echo "PASS sessions limited to admin routes\n";
