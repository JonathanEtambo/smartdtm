<?php
declare(strict_types=1);
// Explicit SmartDTM media copy. Default is read-only; --apply never deletes public files.
if(PHP_SAPI!=='cli')exit(1);
$config=require dirname(__DIR__).'/bootstrap/app.php';
$tenant=(int)($config['church_tenant_id']??0);$apply=in_array('--apply',$argv,true);
if($tenant<1){fwrite(STDERR,"SMARTDTM_CHURCH_TENANT_ID is required\n");exit(2);}
$vod=$config['vod']??[];
if(!is_array($vod)||!is_string($vod['public_root']??null)||($vod['public_root']??'')===''||!is_string($vod['protected_root']??null)||($vod['protected_root']??'')===''){
    fwrite(STDERR,"SmartDTM media configuration incomplete: deploy the matching config/config.php with public_root and protected_root before copying videos.\n");
    exit(2);
}
$public=$vod['public_root'];$private=$vod['protected_root'];
\Chbp\Services\VideoStoragePaths::assertSafe($private,$public);
$db=\Chbp\Services\Database::connect($config);
$s=$db->prepare('SELECT id,video_url,output_file_bytes,output_sha256,media_version FROM replays WHERE tenant_id=:tenant AND video_type="mp4" AND video_url LIKE :prefix AND deleted_at IS NULL ORDER BY id');
$s->execute(['tenant'=>$tenant,'prefix'=>'/uploads/replays/'.$tenant.'/%']);
$summary=['tenant_id'=>$tenant,'mode'=>$apply?'apply':'dry-run','copied'=>0,'already_present'=>0,'missing_source'=>0,'invalid'=>0,'items'=>[]];
foreach($s->fetchAll(PDO::FETCH_ASSOC) as $row){
    $id=(int)$row['id'];$url=(string)$row['video_url'];
    if(!preg_match('#^/uploads/replays/'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.mp4$#D',$url)){$summary['invalid']++;$summary['items'][]=['id'=>$id,'result'=>'invalid_path'];continue;}
    $relative=ltrim($url,'/');$from=rtrim($public,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$relative);
    try{$from=\Chbp\Services\VideoStoragePaths::existingFile($public,$from);}catch(Throwable){$summary['missing_source']++;$summary['items'][]=['id'=>$id,'result'=>'missing_public_source'];continue;}
    $size=filesize($from);$hash=hash_file('sha256',$from);
    if($size===false||$size<1||$hash===false||($row['output_file_bytes']!==null&&(int)$row['output_file_bytes']!==$size)||(!empty($row['output_sha256'])&&!hash_equals((string)$row['output_sha256'],$hash))){$summary['invalid']++;$summary['items'][]=['id'=>$id,'result'=>'integrity_mismatch'];continue;}
    $parts=explode('/',$relative);$target=rtrim($private,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$relative);
    if(is_file($target)){
        try{$target=\Chbp\Services\VideoStoragePaths::existingFile($private,$target);}catch(Throwable){$summary['invalid']++;$summary['items'][]=['id'=>$id,'result'=>'unsafe_destination'];continue;}
        if(filesize($target)!==$size||hash_file('sha256',$target)!==$hash){$summary['invalid']++;$summary['items'][]=['id'=>$id,'result'=>'different_destination'];continue;}
        $summary['already_present']++;$summary['items'][]=['id'=>$id,'result'=>'already_present'];continue;
    }
    if(!$apply){$summary['items'][]=['id'=>$id,'result'=>'ready_to_copy','bytes'=>$size];continue;}
    $dir=\Chbp\Services\VideoStoragePaths::ensureDirectory($private,array_slice($parts,0,-1),0700);
    $temp=$dir.DIRECTORY_SEPARATOR.'.'.bin2hex(random_bytes(12)).'.tmp';
    try{
        $in=fopen($from,'rb');$out=fopen($temp,'xb');if(!$in||!$out)throw new RuntimeException('COPY_OPEN_FAILED');
        try{$copied=stream_copy_to_stream($in,$out);fflush($out);}finally{fclose($out);fclose($in);}
        if($copied!==$size||hash_file('sha256',$temp)!==$hash||!chmod($temp,0600))throw new RuntimeException('COPY_INTEGRITY_FAILED');
        if(!rename($temp,$target))throw new RuntimeException('COPY_RENAME_FAILED');
        $version=$row['media_version']?:bin2hex(random_bytes(16));
        $update=$db->prepare('UPDATE replays SET output_file_bytes=:bytes,output_sha256=:sha,media_version=:version WHERE id=:id AND tenant_id=:tenant AND video_url=:url');
        $update->execute(['bytes'=>$size,'sha'=>$hash,'version'=>$version,'id'=>$id,'tenant'=>$tenant,'url'=>$url]);
        $summary['copied']++;$summary['items'][]=['id'=>$id,'result'=>'copied','bytes'=>$size];
    }catch(Throwable $e){$summary['invalid']++;$summary['items'][]=['id'=>$id,'result'=>'copy_failed'];error_log('SmartDTM protected media copy id='.$id.' '.get_debug_type($e).' '.$e->getMessage());}
    finally{if(is_file($temp))unlink($temp);}
}
echo json_encode($summary,JSON_PRETTY_PRINT|JSON_UNESCAPED_SLASHES)."\n";
