<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}require __DIR__.'/_database_tools.php';try{$done=applySqlFiles(chbpDatabase(),dirname(__DIR__).'/database/migrations');foreach($done as $name)echo "APPLIED $name\n";echo $done?"Migration terminée.\n":"Aucune migration en attente.\n";}catch(Throwable $e){fwrite(STDERR,"Migration interrompue: ".$e->getMessage()."\n");exit(1);}
