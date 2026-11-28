<?php
declare(strict_types=1);
if(PHP_SAPI!=='cli')exit(1);
$config=require dirname(__DIR__).'/bootstrap/app.php';
try{$db=\Chbp\Services\Database::connect($config);}catch(\PDOException $e){fwrite(STDERR,"Database connection failed; SQLSTATE=".$e->getCode()." code=".(int)($e->errorInfo[1]??0)."\n");exit(1);}
if($db->getAttribute(PDO::ATTR_DRIVER_NAME)!=='mysql'){fwrite(STDERR,"This diagnostic requires MySQL.\n");exit(1);}
echo "Configured database: ".($db->query('SELECT DATABASE()')->fetchColumn()?:'[none]')."\n";
$required=[
    'tenants'=>['id'],
    'channels'=>['id','tenant_id','slug','name','description','country_code','language','logo_url','stream_url','stream_type','source_type','availability_status','is_featured','is_visible','status','rights_status','category_id','display_order'],
    'categories'=>['id','tenant_id','slug'],
    'category_translations'=>['category_id','language_code','name'],
];
$query=$db->prepare('SELECT COLUMN_NAME FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME=:table');
foreach($required as $table=>$columns){
    $query->execute(['table'=>$table]);
    $available=$query->fetchAll(PDO::FETCH_COLUMN);
    $missing=array_values(array_diff($columns,$available));
    echo $table.': '.($missing?'MISSING '.implode(',',$missing):'OK')."\n";
}
try{
    $mismatch=(int)$db->query('SELECT COUNT(*) FROM channels c JOIN categories cat ON cat.id=c.category_id WHERE cat.tenant_id<>c.tenant_id')->fetchColumn();
    echo "Cross-tenant category links: $mismatch\n";
}catch(\PDOException $e){echo 'Cross-tenant category check unavailable; SQLSTATE='.$e->getCode().' code='.(int)($e->errorInfo[1]??0)."\n";}
try{
    $tenant=max(1,(int)($argv[1]??1));
    $items=(new \Chbp\Services\ChannelStreamingService($db,$config['streaming']))->publicList($tenant);
    echo "Channel query for tenant $tenant: OK, rows=".count($items)."\n";
}catch(\PDOException $e){
    fwrite(STDERR,'Channel query failed; SQLSTATE='.$e->getCode().' code='.(int)($e->errorInfo[1]??0).' message='.$e->getMessage()."\n");
    exit(2);
}
