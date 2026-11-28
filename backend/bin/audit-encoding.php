<?php
declare(strict_types=1);
use Chbp\Services\Database;
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
$config=require dirname(__DIR__).'/bootstrap/app.php';$db=Database::connect($config);
$targets=['channel_translations'=>['name','description'],'program_translations'=>['title','description'],'replay_translations'=>['title','short_description','full_description'],'news_translations'=>['title','summary','content'],'category_translations'=>['name','description']];
$patterns=['Ãƒ','Ã‚','Ã¢â‚¬','ï¿½',"\u{FFFD}"];$findings=[];
foreach($targets as $table=>$columns){$available=$db->query('SHOW COLUMNS FROM `'.$table.'`')->fetchAll(PDO::FETCH_COLUMN);$columns=array_values(array_intersect($columns,$available));if(!$columns)continue;$rows=$db->query('SELECT id,'.implode(',',array_map(fn($c)=>'`'.$c.'`',$columns)).' FROM `'.$table.'`')->fetchAll();foreach($rows as $row){foreach($columns as $column){$value=(string)($row[$column]??'');foreach($patterns as $pattern){if(str_contains($value,$pattern)){$findings[]=['table'=>$table,'id'=>(int)$row['id'],'column'=>$column,'pattern'=>$pattern,'preview'=>mb_substr($value,0,120)];break;}}}}}
echo json_encode(['mode'=>'audit_only','database_charset'=>$db->query('SELECT @@character_set_database')->fetchColumn(),'database_collation'=>$db->query('SELECT @@collation_database')->fetchColumn(),'count'=>count($findings),'findings'=>$findings],JSON_PRETTY_PRINT|JSON_UNESCAPED_UNICODE|JSON_UNESCAPED_SLASHES).PHP_EOL;
