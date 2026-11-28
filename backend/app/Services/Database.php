<?php
declare(strict_types=1);
namespace Chbp\Services;
use PDO;
final class Database {
    public static function connect(array $config): PDO {
        $database = $config['database'] ?? $config;
        if(str_starts_with((string)$database['dsn'],'mysql:')&&preg_match('/(?:^|;)dbname=;/',(string)$database['dsn']))throw new \RuntimeException('DATABASE_NOT_CONFIGURED');
        return new PDO($database['dsn'],$database['user'],$database['password'],[
            PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES=>false,
        ]);
    }
}
