<?php
declare(strict_types=1);
namespace Chbp\Services;

final class AppReleaseChunkUpload {
    private const MAX_CHUNK = 4194304;
    private const MAX_AGE = 86400;

    public function __construct(private string $stagingRoot,private AppReleaseStorage $storage) {}

    /** A completed result contains `file` and `metadata`; intermediate results contain `next_index`. */
    public function append(array $part,array $input,array $metadata,int $tenant,int $user,int $maxBytes):array {
        $token=(string)($input['upload_id']??'');
        $index=filter_var($input['chunk_index']??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>0,'max_range'=>4095]]);
        $total=filter_var($input['chunk_count']??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>1,'max_range'=>4096]]);
        $size=filter_var($input['total_size']??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>1048576,'max_range'=>$maxBytes]]);
        $chunkBytes=filter_var($input['chunk_bytes']??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>262144,'max_range'=>self::MAX_CHUNK]]);
        if(!preg_match('/^[a-f0-9]{32}$/D',$token)||$index===false||$total===false||$size===false||$chunkBytes===false||$total!==intdiv($size+$chunkBytes-1,$chunkBytes)||$index>=$total)throw new \InvalidArgumentException('CHUNK_REQUEST_INVALID');
        $error=(int)($part['error']??UPLOAD_ERR_NO_FILE);
        if($error!==UPLOAD_ERR_OK)throw new \InvalidArgumentException($error===UPLOAD_ERR_INI_SIZE||$error===UPLOAD_ERR_FORM_SIZE?'PHP_LIMIT':'CHUNK_UPLOAD_FAILED');
        $tmp=(string)($part['tmp_name']??'');
        $expected=min($chunkBytes,$size-$index*$chunkBytes);
        if($tmp===''||!is_uploaded_file($tmp)||!is_file($tmp)||filesize($tmp)!==$expected||(int)($part['size']??0)!==$expected)throw new \InvalidArgumentException('CHUNK_SIZE_INVALID');
        $base=VideoStoragePaths::ensureDirectory($this->stagingRoot,['chunk_uploads'],0700);
        if($index===0)$this->prune($base);
        $dir=VideoStoragePaths::ensureDirectory($base,[$token],0700);
        $statePath=$dir.DIRECTORY_SEPARATOR.'state.json';
        $dataPath=$dir.DIRECTORY_SEPARATOR.'upload.part';
        $lock=fopen($statePath,'c+');
        if($lock===false)throw new \RuntimeException('CHUNK_LOCK_FAILED');
        if(!flock($lock,LOCK_EX)){fclose($lock);throw new \RuntimeException('CHUNK_LOCK_FAILED');}
        $completed=false;
        try {
            if(!chmod($statePath,0600))throw new \RuntimeException('CHUNK_STORE_FAILED');
            $raw=stream_get_contents($lock);
            $state=$raw!==false&&$raw!==''?json_decode($raw,true):null;
            if($state===null){
                if($index!==0)throw new \InvalidArgumentException('CHUNK_SESSION_MISSING');
                $state=['tenant'=>$tenant,'user'=>$user,'size'=>$size,'chunk_bytes'=>$chunkBytes,'count'=>$total,'metadata'=>$metadata,'next'=>0,'received'=>0,'updated'=>time()];
            }
            if(!is_array($state)||($state['tenant']??null)!==$tenant||($state['user']??null)!==$user||($state['size']??null)!==$size||($state['chunk_bytes']??null)!==$chunkBytes||($state['count']??null)!==$total||($state['metadata']??null)!==$metadata)throw new \InvalidArgumentException('CHUNK_SESSION_MISMATCH');
            if(time()-(int)($state['updated']??0)>self::MAX_AGE)throw new \InvalidArgumentException('CHUNK_SESSION_EXPIRED');
            $next=(int)$state['next'];
            if($index>$next)throw new \InvalidArgumentException('CHUNK_ORDER_INVALID');
            if($index===$next){
                if(!is_file($dataPath)&&$next>0)throw new \RuntimeException('CHUNK_DATA_MISSING');
                $output=fopen($dataPath,'c+b');
                if($output===false)throw new \RuntimeException('CHUNK_STORE_FAILED');
                try {
                    if(!chmod($dataPath,0600))throw new \RuntimeException('CHUNK_STORE_FAILED');
                    if(!flock($output,LOCK_EX))throw new \RuntimeException('CHUNK_LOCK_FAILED');
                    $offset=(int)$state['received'];
                    if(fstat($output)['size']!==$offset||fseek($output,$offset)!==0)throw new \RuntimeException('CHUNK_DATA_MISMATCH');
                    $source=fopen($tmp,'rb');if($source===false)throw new \RuntimeException('CHUNK_READ_FAILED');
                    try{$copied=stream_copy_to_stream($source,$output,$expected);}finally{fclose($source);}
                    if($copied!==$expected){ftruncate($output,$offset);throw new \RuntimeException('CHUNK_STORE_FAILED');}
                    if(!fflush($output))throw new \RuntimeException('CHUNK_STORE_FAILED');
                    $state['received']=$offset+$expected;
                    $state['next']=$next+1;
                    $state['updated']=time();
                }finally{fclose($output);}
                $this->saveState($lock,$state);
            }
            if((int)$state['next']!==$total)return ['next_index'=>(int)$state['next'],'received'=>(int)$state['received']];
            if((int)$state['received']!==$size||!is_file($dataPath)||filesize($dataPath)!==$size)throw new \RuntimeException('CHUNK_DATA_MISMATCH');
            $file=$this->storage->assembled($dataPath,(string)$metadata['platform'],$maxBytes);
            $completed=true;
            return ['next_index'=>$total,'received'=>$size,'file'=>$file,'metadata'=>$metadata];
        }finally{
            flock($lock,LOCK_UN);fclose($lock);
            if($completed){if(!unlink($statePath)||!rmdir($dir))error_log('SmartDTM release chunk cleanup failed');}
        }
    }

    private function saveState($handle,array $state):void {
        $json=json_encode($state,JSON_THROW_ON_ERROR);
        if(!rewind($handle)||!ftruncate($handle,0)||fwrite($handle,$json)!==strlen($json)||!fflush($handle))throw new \RuntimeException('CHUNK_STATE_FAILED');
    }

    private function prune(string $base):void {
        foreach(scandir($base)?:[] as $name){
            if(!preg_match('/^[a-f0-9]{32}$/D',$name))continue;
            $dir=$base.DIRECTORY_SEPARATOR.$name;
            $statePath=$dir.DIRECTORY_SEPARATOR.'state.json';
            if(!is_dir($dir)||is_link($dir)||!is_file($statePath)||time()-(int)filemtime($statePath)<self::MAX_AGE)continue;
            $lock=fopen($statePath,'c+');
            if($lock===false)continue;
            $remove=false;
            if(flock($lock,LOCK_EX|LOCK_NB)){
                try{$remove=time()-(int)filemtime($statePath)>=self::MAX_AGE;}
                finally{flock($lock,LOCK_UN);}
            }
            fclose($lock);
            if($remove){$part=$dir.DIRECTORY_SEPARATOR.'upload.part';if(is_file($part))unlink($part);unlink($statePath);rmdir($dir);}
        }
    }
}
