<?php
declare(strict_types=1);
namespace Chbp\Services;

final class UploadService {
    private const IMAGES=['image/png'=>'png','image/jpeg'=>'jpg','image/webp'=>'webp'];
    private const VIDEOS=['video/mp4'=>'mp4','application/mp4'=>'mp4'];
    private const VIDEO_INPUTS=[
        'video/mp4'=>'mp4','application/mp4'=>'mp4',
        'video/quicktime'=>'mov',
        'video/x-matroska'=>'mkv',
        'video/x-msvideo'=>'avi',
        'video/webm'=>'webm',
    ];
    public function image(array $file,int $tenantId,string $root,int $maxMb=5):string {return $this->store($file,$tenantId,$root,$maxMb,self::IMAGES);}
    public function video(array $file,int $tenantId,string $root,int $maxMb=50):string {return $this->store($file,$tenantId,$root,$maxMb,self::VIDEOS,date('Y').DIRECTORY_SEPARATOR.date('m'));}
    /** Stages an original outside public/. A worker must inspect and distribute it. */
    public function sourceVideo(array $file,int $tenantId,string $root,int $maxMb=50):string {
        $relative=$this->store($file,$tenantId,$root,$maxMb,self::VIDEO_INPUTS,date('Y').DIRECTORY_SEPARATOR.date('m'),0700,0600);
        return $relative;
    }
    public function sourceMp4(array $file,int $tenantId,string $root,int $maxMb=50):string {
        return $this->store($file,$tenantId,$root,$maxMb,self::VIDEOS,date('Y').DIRECTORY_SEPARATOR.date('m'),0700,0600);
    }
    public static function postMaxExceeded():bool {
        $limit=self::iniBytes((string)ini_get('post_max_size'));
        return $limit>0&&(int)($_SERVER['CONTENT_LENGTH']??0)>$limit;
    }
    public function subtitle(array $file,int $tenantId,string $root,int $maxMb=1):string {
        if(($file['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_OK)throw new \InvalidArgumentException('UPLOAD_INVALID');
        $name=(string)($file['name']??'');$tmp=(string)($file['tmp_name']??'');$size=(int)($file['size']??0);
        if(strtolower(pathinfo($name,PATHINFO_EXTENSION))!=='vtt'||substr_count($name,'.')>1||$size<7||$size>$maxMb*1024*1024)throw new \InvalidArgumentException('UPLOAD_TYPE_INVALID');
        $mime=(new \finfo(FILEINFO_MIME_TYPE))->file($tmp);if(!in_array($mime,['text/vtt','text/plain','application/octet-stream'],true))throw new \InvalidArgumentException('UPLOAD_TYPE_INVALID');
        $head=file_get_contents($tmp,false,null,0,64);if(!is_string($head)||!preg_match('/^(?:\xEF\xBB\xBF)?WEBVTT/u',$head))throw new \InvalidArgumentException('UPLOAD_TYPE_INVALID');
        return $this->store($file,$tenantId,$root,$maxMb,array_fill_keys(['text/vtt','text/plain','application/octet-stream'],'vtt'),date('Y').DIRECTORY_SEPARATOR.date('m'));
    }
    private function store(array $file,int $tenantId,string $root,int $maxMb,array $types,string $suffix='',int $directoryMode=0755,int $fileMode=0644):string {
        $error=(int)($file['error']??UPLOAD_ERR_NO_FILE);
        if($error!==UPLOAD_ERR_OK)throw new \InvalidArgumentException(match($error){UPLOAD_ERR_INI_SIZE,UPLOAD_ERR_FORM_SIZE=>'UPLOAD_PHP_LIMIT',UPLOAD_ERR_PARTIAL=>'UPLOAD_PARTIAL',UPLOAD_ERR_NO_FILE=>'UPLOAD_NO_FILE',UPLOAD_ERR_NO_TMP_DIR=>'UPLOAD_TMP_DIRECTORY_MISSING',UPLOAD_ERR_CANT_WRITE=>'UPLOAD_TMP_WRITE_FAILED',UPLOAD_ERR_EXTENSION=>'UPLOAD_EXTENSION_BLOCKED',default=>'UPLOAD_INVALID'});
        if(!filter_var(ini_get('file_uploads'),FILTER_VALIDATE_BOOL))throw new \RuntimeException('UPLOAD_DISABLED');
        $size=(int)($file['size']??0);
        $phpLimit=self::iniBytes((string)ini_get('upload_max_filesize'));
        if($size<1||$size>$maxMb*1024*1024||($phpLimit>0&&$size>$phpLimit))throw new \InvalidArgumentException('UPLOAD_TOO_LARGE');
        if($tenantId<1)throw new \InvalidArgumentException('UPLOAD_TENANT_INVALID');
        $tmp=(string)($file['tmp_name']??'');
        if($tmp===''||!is_uploaded_file($tmp)||!is_file($tmp)||!is_readable($tmp))throw new \InvalidArgumentException('UPLOAD_TMP_INVALID');
        $received=filesize($tmp);
        if($received===false||$received!==$size)throw new \RuntimeException('UPLOAD_INTEGRITY_FAILED');
        $mime=(new \finfo(FILEINFO_MIME_TYPE))->file($tmp);if(!is_string($mime)||!isset($types[$mime]))throw new \InvalidArgumentException('UPLOAD_TYPE_INVALID');
        $original=(string)($file['name']??'');$extension=strtolower(pathinfo($original,PATHINFO_EXTENSION));if(($extension!==$types[$mime]&&!($mime==='image/jpeg'&&$extension==='jpeg'&&$types[$mime]==='jpg'))||substr_count($original,'.')>1)throw new \InvalidArgumentException('UPLOAD_EXTENSION_INVALID');
        $parts=[(string)$tenantId];if($suffix!=='')$parts=array_merge($parts,explode(DIRECTORY_SEPARATOR,$suffix));
        try{$dir=VideoStoragePaths::ensureDirectory($root,$parts,$directoryMode);}
        catch(\ErrorException $e){throw new \RuntimeException('UPLOAD_DIRECTORY_CREATE_FAILED',0,$e);}
        $free=disk_free_space($dir);if($free!==false&&$free<$size*2)throw new \RuntimeException('UPLOAD_DISK_FULL');
        $name=bin2hex(random_bytes(20)).'.'.$types[$mime];$target=$dir.DIRECTORY_SEPARATOR.$name;
        try{if(!move_uploaded_file($tmp,$target))throw new \RuntimeException('UPLOAD_MOVE_FAILED');}
        catch(\Throwable $e){
            if(is_file($target)){try{if(!unlink($target))error_log('SmartDTM partial upload cleanup failed');}catch(\Throwable $cleanup){error_log('SmartDTM partial upload cleanup: '.get_debug_type($cleanup));}}
            throw new \RuntimeException('UPLOAD_MOVE_FAILED',0,$e);
        }
        try {
            clearstatcache(true,$target);
            if(!is_file($target)||filesize($target)!==$received)throw new \RuntimeException('UPLOAD_INTEGRITY_FAILED');
            try{if(!chmod($target,$fileMode))throw new \RuntimeException('UPLOAD_PERMISSIONS_FAILED');}
            catch(\ErrorException $e){throw new \RuntimeException('UPLOAD_PERMISSIONS_FAILED',0,$e);}
            clearstatcache(true,$target);
            if(!is_file($target)||!is_readable($target)||filesize($target)!==$received)throw new \RuntimeException('UPLOAD_INTEGRITY_FAILED');
        }catch(\Throwable $e){if(is_file($target)){try{if(!unlink($target))error_log('SmartDTM upload orphan cleanup failed');}catch(\Throwable $cleanup){error_log('SmartDTM upload orphan cleanup failed: '.get_debug_type($cleanup));}}throw $e;}
        return implode('/',$parts).'/'.$name;
    }
    private static function iniBytes(string $value):int {
        if(!preg_match('/^\s*(\d+)\s*([KMG])?\s*$/i',$value,$m))return 0;
        $amount=(int)$m[1];$power=match(strtoupper($m[2]??'')){'K'=>1,'M'=>2,'G'=>3,default=>0};
        return $amount*(1024**$power);
    }
}
