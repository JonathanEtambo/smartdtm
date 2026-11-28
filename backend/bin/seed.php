<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}require __DIR__.'/_database_tools.php';try{$done=applySqlFiles(chbpDatabase(),dirname(__DIR__).'/database/seeders','seeder');foreach($done as $name)echo "SEEDED $name\n";echo $done?"Seed terminé.\n":"Aucun seeder en attente.\n";}catch(Throwable $e){fwrite(STDERR,"Seeder interrompu: ".$e->getMessage()."\n");exit(1);}
