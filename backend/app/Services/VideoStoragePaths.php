<?php
declare(strict_types=1);
namespace Chbp\Services;

final class VideoStoragePaths {
    public static function assertSafe(string $privateRoot,string $publicRoot):void {
        $private=self::normalize($privateRoot);
        $public=self::normalize($publicRoot);
        if(self::within($private,$public))throw new \InvalidArgumentException('PRIVATE_VIDEO_ROOT_INSIDE_PUBLIC');
        if(self::within($public,$private))throw new \InvalidArgumentException('PUBLIC_VIDEO_ROOT_INSIDE_PRIVATE');
    }

    /** Create a directory below an absolute configured root, rejecting links outside it. */
    public static function ensureDirectory(string $root,array $parts=[],int $mode=0755):string {
        self::normalize($root);
        if(!is_dir($root)&&!mkdir($root,$mode,true)&&!is_dir($root))throw new \RuntimeException('VIDEO_ROOT_CREATE_FAILED');
        $base=realpath($root);
        if($base===false||!is_dir($base))throw new \RuntimeException('VIDEO_ROOT_UNAVAILABLE');
        $path=$base;
        foreach($parts as $part){
            $part=(string)$part;
            if(!preg_match('/^[A-Za-z0-9_-]+$/D',$part))throw new \InvalidArgumentException('VIDEO_PATH_SEGMENT_INVALID');
            $next=$path.DIRECTORY_SEPARATOR.$part;
            if(!is_dir($next)&&!mkdir($next,$mode)&&!is_dir($next))throw new \RuntimeException('VIDEO_DIRECTORY_CREATE_FAILED');
            $resolved=realpath($next);
            if($resolved===false||!self::within($resolved,$base))throw new \RuntimeException('VIDEO_DIRECTORY_OUTSIDE_ROOT');
            $path=$resolved;
        }
        if(!is_writable($path))throw new \RuntimeException('VIDEO_DIRECTORY_NOT_WRITABLE');
        return $path;
    }

    public static function existingFile(string $root,string $path):string {
        self::normalize($root);
        $base=realpath($root);
        $file=realpath($path);
        if($base===false||$file===false||!self::within($file,$base)||!is_file($file))throw new \RuntimeException('VIDEO_FILE_OUTSIDE_ROOT_OR_MISSING');
        return $file;
    }

    private static function within(string $path,string $root):bool {
        $path=str_replace('\\','/',$path);
        $root=rtrim(str_replace('\\','/',$root),'/');
        if(DIRECTORY_SEPARATOR==='\\'){$path=strtolower($path);$root=strtolower($root);}
        return $path===$root||str_starts_with($path,$root.'/');
    }

    private static function normalize(string $path):string {
        $path=str_replace('\\','/',$path);
        if(!preg_match('#^(?:[A-Za-z]:/|/)#',$path)||preg_match('#(?:^|/)\.\.?(/|$)#',$path))throw new \InvalidArgumentException('VIDEO_ROOT_INVALID');
        $real=realpath($path);
        if($real!==false)$path=str_replace('\\','/',$real);
        else {
            $missing=[];$parent=$path;
            while(realpath($parent)===false){
                $next=dirname($parent);
                if($next===$parent)throw new \InvalidArgumentException('VIDEO_ROOT_INVALID');
                array_unshift($missing,basename($parent));$parent=$next;
            }
            $path=str_replace('\\','/',(string)realpath($parent)).'/'.implode('/',$missing);
        }
        $path=rtrim($path,'/');if($path==='')$path='/';elseif(preg_match('/^[A-Za-z]:$/D',$path))$path.='/';
        return DIRECTORY_SEPARATOR==='\\'?strtolower($path):$path;
    }
}
