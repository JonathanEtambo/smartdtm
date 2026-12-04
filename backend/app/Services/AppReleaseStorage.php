<?php
declare(strict_types=1);
namespace Chbp\Services;

final class AppReleaseStorage {
    public function __construct(private string $root,private string $stagingRoot,private string $publicRoot) {
        VideoStoragePaths::assertSafe($root,$publicRoot);
        VideoStoragePaths::assertSafe($stagingRoot,$publicRoot);
    }

    public function uploaded(array $file,string $platform,int $maxBytes):array {
        $error=(int)($file['error']??UPLOAD_ERR_NO_FILE);
        if($error!==UPLOAD_ERR_OK)throw new \InvalidArgumentException(match($error){UPLOAD_ERR_INI_SIZE,UPLOAD_ERR_FORM_SIZE=>'PHP_LIMIT',UPLOAD_ERR_PARTIAL=>'PARTIAL_UPLOAD',UPLOAD_ERR_NO_FILE=>'FILE_REQUIRED',UPLOAD_ERR_NO_TMP_DIR=>'TMP_DIR_MISSING',UPLOAD_ERR_CANT_WRITE=>'TMP_WRITE_FAILED',default=>'UPLOAD_FAILED'});
        $tmp=(string)($file['tmp_name']??'');$size=(int)($file['size']??0);
        if(strtolower((string)pathinfo((string)($file['name']??''),PATHINFO_EXTENSION))!==$this->extension($platform))throw new \InvalidArgumentException('FILE_EXTENSION_INVALID');
        if($tmp===''||!is_uploaded_file($tmp)||!is_file($tmp))throw new \InvalidArgumentException('TMP_FILE_INVALID');
        $this->assertSize($tmp,$size,$maxBytes);
        $this->validate($tmp,$platform,$size);
        $directory=VideoStoragePaths::ensureDirectory($this->root,[],0700);
        $this->assertDestinationSpace($directory,$size);
        $key=bin2hex(random_bytes(32)).'.'.$this->extension($platform);
        $target=$directory.DIRECTORY_SEPARATOR.$key;
        if(!move_uploaded_file($tmp,$target))throw new \RuntimeException('STORE_FAILED');
        return $this->verifyStored($target,$key,$size);
    }

    public function staged(string $name,string $platform,int $maxBytes):array {
        if(!preg_match('/^[A-Za-z0-9][A-Za-z0-9._-]{0,179}\.(apk|exe)$/D',$name)||str_contains($name,'..'))throw new \InvalidArgumentException('STAGED_NAME_INVALID');
        if(strtolower((string)pathinfo($name,PATHINFO_EXTENSION))!==$this->extension($platform))throw new \InvalidArgumentException('FILE_EXTENSION_INVALID');
        return $this->assembled($this->stagingRoot.DIRECTORY_SEPARATOR.$name,$platform,$maxBytes);
    }

    /** Finalize a file assembled below the private staging root. */
    public function assembled(string $path,string $platform,int $maxBytes):array {
        $source=VideoStoragePaths::existingFile($this->stagingRoot,$path);
        $size=filesize($source);if($size===false)throw new \RuntimeException('STAGED_FILE_INVALID');
        $this->assertSize($source,$size,$maxBytes);$this->validate($source,$platform,$size);
        $directory=VideoStoragePaths::ensureDirectory($this->root,[],0700);
        $sourceStat=stat($source);$targetStat=stat($directory);
        if($sourceStat===false||$targetStat===false||$sourceStat['dev']!==$targetStat['dev'])$this->assertDestinationSpace($directory,$size);
        $key=bin2hex(random_bytes(32)).'.'.$this->extension($platform);
        $target=$directory.DIRECTORY_SEPARATOR.$key;
        if(!rename($source,$target))throw new \RuntimeException('STAGED_MOVE_FAILED');
        return $this->verifyStored($target,$key,$size);
    }

    public function path(string $key):string {
        if(!preg_match('/^[a-f0-9]{64}\.(apk|exe)$/D',$key))throw new \InvalidArgumentException('STORAGE_KEY_INVALID');
        return VideoStoragePaths::existingFile($this->root,$this->root.DIRECTORY_SEPARATOR.$key);
    }

    public function available(array $item):bool {
        try {$path=$this->path((string)($item['storage_key']??''));return filesize($path)===(int)($item['file_size']??-1);}
        catch(\Throwable){return false;}
    }

    public function discard(string $key):void {
        try {$path=$this->path($key);if(!unlink($path))error_log('SmartDTM release orphan cleanup failed');}
        catch(\Throwable $e){error_log('SmartDTM release orphan cleanup: '.get_debug_type($e));}
    }

    private function verifyStored(string $target,string $key,int $expected):array {
        try {
            if(!chmod($target,0600))throw new \RuntimeException('STORED_PERMISSIONS_FAILED');
            clearstatcache(true,$target);
            if(!is_file($target)||!is_readable($target)||filesize($target)!==$expected)throw new \RuntimeException('STORED_SIZE_MISMATCH');
            $hash=hash_file('sha256',$target);
            if(!is_string($hash)||!preg_match('/^[a-f0-9]{64}$/D',$hash))throw new \RuntimeException('STORED_HASH_FAILED');
            return ['storage_key'=>$key,'file_size'=>$expected,'sha256'=>$hash];
        }catch(\Throwable $e){
            if(is_file($target)){
                try {if(!unlink($target))error_log('SmartDTM release cleanup failed');}
                catch(\Throwable){error_log('SmartDTM release cleanup failed');}
            }
            throw $e;
        }
    }

    private function assertSize(string $path,int $size,int $maxBytes):void {
        if($size<1048576||$size>$maxBytes||filesize($path)!==$size)throw new \InvalidArgumentException('FILE_SIZE_INVALID');
    }

    private function assertDestinationSpace(string $directory,int $size):void {
        $free=disk_free_space($directory);
        if($free!==false&&$free<$size)throw new \RuntimeException('DISK_SPACE_LOW');
    }

    private function validate(string $path,string $platform,int $size):void {
        $handle=fopen($path,'rb');if($handle===false)throw new \RuntimeException('FILE_UNREADABLE');
        try {
            if($platform==='android')$this->validateApk($handle,$size);
            elseif($platform==='windows')$this->validateExe($handle,$size);
            else throw new \InvalidArgumentException('PLATFORM_INVALID');
        }finally{fclose($handle);}
    }

    private function validateApk($handle,int $size):void {
        if(fread($handle,4)!=="PK\x03\x04")throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
        $tailSize=min($size,65557);fseek($handle,$size-$tailSize);$tail=fread($handle,$tailSize);
        $eocd=is_string($tail)?strrpos($tail,"PK\x05\x06"):false;
        if($eocd===false||strlen($tail)-$eocd<22)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
        $entries=unpack('v',substr($tail,$eocd+10,2))[1];
        $centralSize=unpack('V',substr($tail,$eocd+12,4))[1];
        $centralOffset=unpack('V',substr($tail,$eocd+16,4))[1];
        if($entries<2||$entries>20000||$centralSize>16777216||$centralOffset+$centralSize>$size)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
        fseek($handle,$centralOffset);$directory=fread($handle,$centralSize);
        if(!is_string($directory)||strlen($directory)!==$centralSize)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
        $offset=0;$manifest=false;$classes=false;
        for($i=0;$i<$entries;$i++){
            if(substr($directory,$offset,4)!=="PK\x01\x02"||$offset+46>$centralSize)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
            $nameLength=unpack('v',substr($directory,$offset+28,2))[1];
            $extraLength=unpack('v',substr($directory,$offset+30,2))[1];
            $commentLength=unpack('v',substr($directory,$offset+32,2))[1];
            $name=substr($directory,$offset+46,$nameLength);
            if($name==='AndroidManifest.xml')$manifest=true;
            if($name==='classes.dex')$classes=true;
            $offset+=46+$nameLength+$extraLength+$commentLength;
            if($offset>$centralSize)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
        }
        if(!$manifest||!$classes)throw new \InvalidArgumentException('APK_STRUCTURE_INVALID');
    }

    private function validateExe($handle,int $size):void {
        if($size<2097152||fread($handle,2)!=='MZ')throw new \InvalidArgumentException('INSTALLER_STRUCTURE_INVALID');
        fseek($handle,60);$offsetBytes=fread($handle,4);
        if(!is_string($offsetBytes)||strlen($offsetBytes)!==4)throw new \InvalidArgumentException('INSTALLER_STRUCTURE_INVALID');
        $offset=unpack('V',$offsetBytes)[1];
        if($offset<64||$offset>$size-4)throw new \InvalidArgumentException('INSTALLER_STRUCTURE_INVALID');
        fseek($handle,$offset);if(fread($handle,4)!=="PE\0\0")throw new \InvalidArgumentException('INSTALLER_STRUCTURE_INVALID');
        rewind($handle);
        $header=fread($handle,min($size,4194304));
        if(!is_string($header)||!str_contains($header,'Inno Setup Setup Data'))throw new \InvalidArgumentException('INSTALLER_STRUCTURE_INVALID');
    }

    private function extension(string $platform):string{return $platform==='android'?'apk':'exe';}
}
