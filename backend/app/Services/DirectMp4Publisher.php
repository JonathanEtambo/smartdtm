<?php
declare(strict_types=1);
namespace Chbp\Services;

final class DirectMp4Publisher {
    public function __construct(private string $privateRoot,private string $publicRoot,private Mp4Inspector $inspector=new Mp4Inspector()) {
        VideoStoragePaths::assertSafe($privateRoot,$publicRoot);
    }
    /** A deterministic output name lets an interrupted request be retried without duplicate media. */
    public function publish(int $tenant,string $key,?int $expectedBytes=null):array {
        if($tenant<1||!preg_match('#^'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.mp4$#D',$key))throw new \RuntimeException('MP4_SOURCE_KEY_INVALID');
        $source=VideoStoragePaths::existingFile($this->privateRoot,rtrim($this->privateRoot,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$key));
        if(!is_readable($source))throw new \RuntimeException('MP4_UNREADABLE');
        $media=$this->inspector->inspect($source);
        if($expectedBytes!==null&&$media['bytes']!==$expectedBytes)throw new \RuntimeException('MP4_SIZE_MISMATCH');
        if(!is_string($media['sha256'])||strlen($media['sha256'])!==64)throw new \RuntimeException('MP4_INTEGRITY_FAILED');
        $parts=explode('/',$key);$directory=VideoStoragePaths::ensureDirectory($this->publicRoot,['uploads','replays',(string)$tenant,$parts[1],$parts[2]],0755);
        $relative='/uploads/replays/'.$key;$target=$directory.DIRECTORY_SEPARATOR.$parts[3];
        if(is_file($target)){$this->verify($target,$media);return ['url'=>$relative]+$media;}
        $free=disk_free_space($directory);if($free!==false&&$free<$media['bytes']*2)throw new \RuntimeException('OUTPUT_DISK_FULL');
        $temporary=$directory.DIRECTORY_SEPARATOR.'.'.bin2hex(random_bytes(16)).'.tmp';
        try {
            $input=fopen($source,'rb');$output=fopen($temporary,'xb');
            if($input===false||$output===false){if(is_resource($input))fclose($input);if(is_resource($output))fclose($output);throw new \RuntimeException('MP4_COPY_FAILED');}
            try{$copied=stream_copy_to_stream($input,$output);if(!fflush($output))throw new \RuntimeException('MP4_COPY_FAILED');}
            finally{fclose($output);fclose($input);}
            if($copied!==$media['bytes']||!chmod($temporary,0644))throw new \RuntimeException('MP4_COPY_FAILED');
            $this->verify($temporary,$media);
            if(is_file($target)){$this->verify($target,$media);return ['url'=>$relative]+$media;}
            if(!rename($temporary,$target))throw new \RuntimeException('MP4_PUBLISH_FAILED');
            $this->verify($target,$media);
            return ['url'=>$relative]+$media;
        } finally {if(is_file($temporary))unlink($temporary);}
    }
    private function verify(string $path,array $media):void {
        $path=VideoStoragePaths::existingFile($this->publicRoot,$path);
        clearstatcache(true,$path);
        if(!is_file($path)||!is_readable($path)||filesize($path)!==$media['bytes']||hash_file('sha256',$path)!==$media['sha256'])throw new \RuntimeException('MP4_INTEGRITY_FAILED');
    }
}
