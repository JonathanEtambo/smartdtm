<?php
declare(strict_types=1);
namespace Chbp\Support;

final class RateLimiter {
    public static function allow(string $key,int $limit,int $windowSeconds,string $directory):bool {
        if(!is_dir($directory)&&!mkdir($directory,0750,true))return false;
        $file=rtrim($directory,'/\\').DIRECTORY_SEPARATOR.hash('sha256',$key).'.json';$handle=@fopen($file,'c+');if(!$handle)return false;
        try{if(!flock($handle,LOCK_EX))return false;$raw=stream_get_contents($handle);$state=json_decode($raw?:'{}',true);$now=time();if(!is_array($state)||($state['reset']??0)<=$now)$state=['count'=>0,'reset'=>$now+$windowSeconds];if((int)$state['count']>=$limit)return false;$state['count']++;ftruncate($handle,0);rewind($handle);fwrite($handle,json_encode($state));fflush($handle);return true;}finally{flock($handle,LOCK_UN);fclose($handle);}
    }
}
