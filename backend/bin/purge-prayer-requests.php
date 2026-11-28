<?php
declare(strict_types=1);
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
require dirname(__DIR__).'/bootstrap/autoload.php';
$config = require dirname(__DIR__).'/bootstrap/app.php';
$days = max(30, min(365, (int)($_ENV['PRAYER_RETENTION_DAYS'] ?? $_SERVER['PRAYER_RETENTION_DAYS'] ?? getenv('PRAYER_RETENTION_DAYS') ?: 90)));
$db = \Chbp\Services\Database::connect($config);
$before = gmdate('Y-m-d H:i:s', time() - $days*86400);
$query = $db->prepare('DELETE FROM prayer_requests WHERE created_at < ?');
$query->execute([$before]);
echo 'Purged '.$query->rowCount()." expired prayer requests.\n";
