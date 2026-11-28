<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';$db=Chbp\Services\Database::connect($config);
$directory=dirname(__DIR__).'/storage/private/backups';if(!is_dir($directory)&&!mkdir($directory,0750,true))throw new RuntimeException('Impossible de créer le dossier de sauvegarde.');
$file=$directory.'/chbp-'.date('Ymd-His').'.sql';$out=fopen($file,'xb');if(!$out)throw new RuntimeException('Impossible de créer la sauvegarde.');
$write=static function(string $sql)use($out):void{if(fwrite($out,$sql)===false)throw new RuntimeException('Écriture de sauvegarde impossible.');};
try{
 $write("SET NAMES utf8mb4;\nSET FOREIGN_KEY_CHECKS=0;\n\n");
 $objects=$db->query('SHOW FULL TABLES')->fetchAll(PDO::FETCH_NUM);
 foreach($objects as [$name,$type]){
  $quoted='`'.str_replace('`','``',$name).'`';$create=$db->query('SHOW CREATE '.($type==='VIEW'?'VIEW':'TABLE').' '.$quoted)->fetch(PDO::FETCH_NUM);
  $write('DROP '.($type==='VIEW'?'VIEW':'TABLE').' IF EXISTS '.$quoted.";\n".$create[1].";\n\n");
  if($type!=='BASE TABLE')continue;
  $rows=$db->query('SELECT * FROM '.$quoted);while($row=$rows->fetch(PDO::FETCH_ASSOC)){$columns=array_map(static fn($c)=>'`'.str_replace('`','``',$c).'`',array_keys($row));$values=array_map(static fn($v)=>$v===null?'NULL':$db->quote((string)$v),array_values($row));$write('INSERT INTO '.$quoted.'('.implode(',',$columns).') VALUES('.implode(',',$values).");\n");}$write("\n");
 }
 foreach($db->query('SHOW TRIGGERS')->fetchAll(PDO::FETCH_ASSOC) as $trigger){$name=$trigger['Trigger'];$create=$db->query('SHOW CREATE TRIGGER `'.str_replace('`','``',$name).'`')->fetch(PDO::FETCH_ASSOC);$statement=$create['SQL Original Statement']??$create['Create Trigger']??null;if($statement)$write("DROP TRIGGER IF EXISTS `{$name}`;\n{$statement};\n\n");}
 $write("SET FOREIGN_KEY_CHECKS=1;\n");fclose($out);chmod($file,0640);clearstatcache(true,$file);$size=filesize($file);if(!$size)throw new RuntimeException('La sauvegarde produite est vide.');echo "BACKUP_OK\nFichier: {$file}\nDate: ".date(DATE_ATOM)."\nTaille: {$size} octets\n";
}catch(Throwable $e){fclose($out);@unlink($file);fwrite(STDERR,"BACKUP_FAILED: {$e->getMessage()}\n");exit(1);}
