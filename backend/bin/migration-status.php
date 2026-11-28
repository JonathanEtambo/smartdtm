<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}require __DIR__.'/_database_tools.php';$db=chbpDatabase();ensureMigrationTable($db);$rows=$db->query('SELECT migration,executed_at FROM schema_migrations ORDER BY migration')->fetchAll();printf("%-55s %s\n",'Migration','Date');foreach($rows as $r)printf("%-55s %s\n",$r['migration'],$r['executed_at']);
