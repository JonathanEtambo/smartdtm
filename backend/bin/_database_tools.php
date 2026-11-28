<?php
declare(strict_types=1);
use Chbp\Services\Database;
function chbpDatabase():PDO {$config=require dirname(__DIR__).'/bootstrap/app.php';return Database::connect($config);}
function ensureMigrationTable(PDO $db):void {$db->exec('CREATE TABLE IF NOT EXISTS schema_migrations (migration VARCHAR(255) PRIMARY KEY,executed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4');}
function sqlFiles(string $folder):array {$files=glob($folder.'/*.sql')?:[];sort($files,SORT_NATURAL);return $files;}
function applySqlFiles(PDO $db,string $folder,string $kind='migration'):array {
    ensureMigrationTable($db);$applied=[];
    foreach(sqlFiles($folder) as $file){
        $name=basename($file);$key=$kind.':'.$name;
        $check=$db->prepare('SELECT COUNT(*) FROM schema_migrations WHERE migration=:name');
        $check->execute(['name'=>$key]);if((int)$check->fetchColumn()>0)continue;
        $sql=(string)file_get_contents($file);
        // The historical 001 file creates/selects `chbp`. Migration runners
        // must stay inside the database selected by .env (especially tests).
        $sql=preg_replace('/^CREATE DATABASE[^;]+;\s*/mi','',$sql)??$sql;
        $sql=preg_replace('/^USE\s+`?chbp`?\s*;\s*/mi','',$sql)??$sql;
        $transactional=!preg_match('/\b(CREATE|ALTER|DROP|TRUNCATE)\b/i',$sql);
        if($transactional)$db->beginTransaction();
        try{$db->exec($sql);$record=$db->prepare('INSERT INTO schema_migrations(migration) VALUES(:name)');$record->execute(['name'=>$key]);if($db->inTransaction())$db->commit();$applied[]=$name;}
        catch(Throwable $e){if($db->inTransaction())$db->rollBack();throw $e;}
    }
    return $applied;
}
