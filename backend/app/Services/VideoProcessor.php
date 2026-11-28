<?php
declare(strict_types=1);
namespace Chbp\Services;

use PDO;

/** CLI-only processor. No external command is executed from an HTTP request. */
final class VideoProcessor {
    private string $outcome='empty';
    public function __construct(
        private PDO $db,
        private string $privateRoot,
        private string $publicRoot,
        private string $ffprobe='ffprobe',
        private string $ffmpeg='ffmpeg',
        private int $threads=2,
    ) {VideoStoragePaths::assertSafe($privateRoot,$publicRoot);}

    public function outcome():string {return $this->outcome;}

    public function processNext(): bool {
        $privateRoot=VideoStoragePaths::ensureDirectory($this->privateRoot,[],0700);
        $lock=fopen($privateRoot.DIRECTORY_SEPARATOR.'.video-worker.lock','c');
        if($lock===false)throw new \RuntimeException('WORKER_LOCK_UNAVAILABLE');
        if(!flock($lock,LOCK_EX|LOCK_NB)){fclose($lock);$this->outcome='busy';return false;}
        $databaseLock=null;
        try {
            if($this->db->getAttribute(PDO::ATTR_DRIVER_NAME)==='mysql'){
                $schema=(string)$this->db->query('SELECT DATABASE()')->fetchColumn();
                $databaseLock='smartdtm_vod_'.substr(hash('sha256',$schema),0,24);
                $s=$this->db->prepare('SELECT GET_LOCK(:name,0)');$s->execute(['name'=>$databaseLock]);
                if((int)$s->fetchColumn()!==1){$this->outcome='busy';return false;}
            }
            $this->recoverAbandoned();
            $processed=$this->processQueued();$this->outcome=$processed?'processed':'empty';return $processed;
        } finally {
            if($databaseLock!==null){try{$s=$this->db->prepare('SELECT RELEASE_LOCK(:name)');$s->execute(['name'=>$databaseLock]);}catch(\Throwable $e){error_log('SmartDTM worker lock release: '.get_debug_type($e));}}
            flock($lock,LOCK_UN);fclose($lock);
        }
    }

    private function recoverAbandoned():void {
        $cutoff=gmdate('Y-m-d H:i:s',time()-4*3600);
        $s=$this->db->prepare("UPDATE replays SET encoding_status='pending',encoding_error='WORKER_INTERRUPTED_REQUEUED',encoding_started_at=NULL,encoding_queued_at=:queued WHERE encoding_status='running' AND encoding_started_at IS NOT NULL AND encoding_started_at<:cutoff");
        $s->execute(['cutoff'=>$cutoff,'queued'=>gmdate('Y-m-d H:i:s')]);
        if($s->rowCount()>0)$this->log(0,'requeued abandoned jobs='.$s->rowCount());
    }

    private function processQueued():bool {
        $row=$this->db->query("SELECT id,tenant_id,original_storage_key,original_format,rights_confirmed_at,requested_status FROM replays WHERE encoding_status='pending' ORDER BY id LIMIT 1")->fetch(PDO::FETCH_ASSOC);
        if(!$row)return false;
        $id=(int)$row['id'];
        $claim=$this->db->prepare("UPDATE replays SET encoding_status='running',status='processing',encoding_error=NULL,encoding_started_at=:started,encoding_finished_at=NULL WHERE id=:id AND encoding_status='pending'");
        $claim->execute(['id'=>$id,'started'=>gmdate('Y-m-d H:i:s')]);
        if($claim->rowCount()!==1)return true;
        $output=null;
        try {
            if(empty($row['rights_confirmed_at']))throw new \RuntimeException('RIGHTS_NOT_CONFIRMED');
            $key=(string)$row['original_storage_key'];
            $tenant=(int)$row['tenant_id'];
            if($tenant<1||!preg_match('#^'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.(mp4|mov|mkv|avi|webm)$#D',$key))throw new \RuntimeException('SOURCE_KEY_INVALID');
            $source=rtrim($this->privateRoot,'/\\').DIRECTORY_SEPARATOR.str_replace('/',DIRECTORY_SEPARATOR,$key);
            try{$source=VideoStoragePaths::existingFile($this->privateRoot,$source);}catch(\RuntimeException){throw new \RuntimeException('SOURCE_MISSING_OR_OUTSIDE_ROOT');}
            if(!is_readable($source)||filesize($source)<1)throw new \RuntimeException('SOURCE_MISSING');
            if(!is_writable(dirname($source)))throw new \RuntimeException('SOURCE_DIRECTORY_NOT_WRITABLE');
            $probe=$this->probe($source);
            if($probe===null||!$this->hasVideo($probe))throw new \RuntimeException('SOURCE_PROBE_FAILED');
            $parts=explode('/',$key);
            $basename=bin2hex(random_bytes(20)).'.mp4';
            $relative='/uploads/replays/'.$tenant.'/'.$parts[1].'/'.$parts[2].'/'.$basename;
            $directory=VideoStoragePaths::ensureDirectory($this->publicRoot,['uploads','replays',(string)$tenant,$parts[1],$parts[2]],0755);
            $output=$directory.DIRECTORY_SEPARATOR.$basename;
            $free=disk_free_space($directory);
            if($free!==false&&$free<max(100*1024*1024,filesize($source)*2))throw new \RuntimeException('OUTPUT_DISK_FULL');
            $privateFree=disk_free_space(dirname($source));
            if($privateFree!==false&&$privateFree<filesize($source)*2)throw new \RuntimeException('PRIVATE_DISK_FULL');
            $temporary=$source.'.processing.mp4';
            if(is_file($temporary))unlink($temporary);
            try {
                $compatible=strtolower((string)$row['original_format'])==='mp4'&&$this->compatible($probe);
                if($compatible){if(!copy($source,$temporary))throw new \RuntimeException('COPY_FAILED');}
                else {
                    $this->run([$this->ffmpeg,'-nostdin','-loglevel','error','-nostats','-y','-i',$source,'-map','0:v:0','-map','0:a:0?','-c:v','libx264','-preset','veryfast','-crf','23','-threads',(string)max(1,min(4,$this->threads)),'-pix_fmt','yuv420p','-c:a','aac','-b:a','128k','-movflags','+faststart',$temporary]);
                }
                $result=$this->probe($temporary);
                if($result===null||!$this->compatible($result))throw new \RuntimeException('OUTPUT_PROBE_FAILED');
                $size=filesize($temporary);
                $sha=hash_file('sha256',$temporary);
                if($size===false||$size<1||$sha===false)throw new \RuntimeException('OUTPUT_INVALID');
                if(!rename($temporary,$output))throw new \RuntimeException('OUTPUT_MOVE_FAILED');
                @chmod($output,0644);
                clearstatcache(true,$output);
                if(!is_file($output)||!is_readable($output)||filesize($output)!==$size||hash_file('sha256',$output)!==$sha)throw new \RuntimeException('OUTPUT_INTEGRITY_FAILED');
                $status=in_array($row['requested_status'],['published','scheduled','unpublished'],true)?$row['requested_status']:'draft';
                $duration=max(0,(int)round((float)($result['format']['duration']??0)));
                $update=$this->db->prepare("UPDATE replays SET video_type='mp4',video_url=:url,duration_seconds=:duration,status=:status,encoding_status='ready',encoding_error=NULL,media_verified_at=NOW(),output_file_bytes=:bytes,output_sha256=:sha,media_version=:version,encoded_at=NOW(),encoding_finished_at=NOW() WHERE id=:id AND encoding_status='running'");
                $update->execute(['url'=>$relative,'duration'=>$duration,'status'=>$status,'bytes'=>$size,'sha'=>$sha,'version'=>bin2hex(random_bytes(16)),'id'=>$id]);
                if($update->rowCount()!==1)throw new \RuntimeException('OUTPUT_DB_UPDATE_FAILED');
                $this->log($id,'ready; '.($compatible?'copied':'transcoded').'; bytes='.$size);
            }finally{if(is_file($temporary))unlink($temporary);}
        }catch(\Throwable $e){
            if($output!==null&&is_file($output))unlink($output);
            $this->db->prepare("UPDATE replays SET encoding_status='failed',status='failed',encoding_error=:error,encoding_finished_at=:finished WHERE id=:id AND encoding_status='running'")->execute(['error'=>substr($e->getMessage(),0,500),'finished'=>gmdate('Y-m-d H:i:s'),'id'=>$id]);
            $this->log($id,'failed; '.$e->getMessage());
        }
        return true;
    }

    private function probe(string $path): ?array {
        if(!function_exists('proc_open'))throw new \RuntimeException('PROC_OPEN_UNAVAILABLE');
        $pipes=[];
        $process=@proc_open([$this->ffprobe,'-v','error','-show_entries','format=duration:stream=codec_type,codec_name','-of','json',$path],[0=>['pipe','r'],1=>['pipe','w'],2=>['pipe','w']],$pipes,null,null,['bypass_shell'=>true]);
        if(!is_resource($process))throw new \RuntimeException('FFPROBE_NOT_AVAILABLE');
        fclose($pipes[0]);
        $json=stream_get_contents($pipes[1],1048576);fclose($pipes[1]);
        $error=stream_get_contents($pipes[2],4096);fclose($pipes[2]);
        $code=proc_close($process);
        if($code!==0){$this->log(0,'ffprobe failed: '.trim((string)$error));return null;}
        $value=json_decode((string)$json,true);
        return is_array($value)?$value:null;
    }

    private function hasVideo(array $probe): bool {
        foreach($probe['streams']??[] as $stream)if(($stream['codec_type']??'')==='video')return true;
        return false;
    }

    private function compatible(array $probe): bool {
        $video=false;
        foreach($probe['streams']??[] as $stream){
            if(($stream['codec_type']??'')==='video'){
                if(($stream['codec_name']??'')!=='h264')return false;
                $video=true;
            }
            if(($stream['codec_type']??'')==='audio'&&($stream['codec_name']??'')!=='aac')return false;
        }
        return $video;
    }

    private function run(array $command): void {
        if(!function_exists('proc_open'))throw new \RuntimeException('PROC_OPEN_UNAVAILABLE');
        $logfile=rtrim($this->privateRoot,'/\\').DIRECTORY_SEPARATOR.'processing.log';
        $pipes=[];
        $process=@proc_open($command,[0=>['pipe','r'],1=>['file',$logfile,'a'],2=>['file',$logfile,'a']],$pipes,null,null,['bypass_shell'=>true]);
        if(!is_resource($process))throw new \RuntimeException('FFMPEG_NOT_AVAILABLE');
        fclose($pipes[0]);
        if(proc_close($process)!==0)throw new \RuntimeException('TRANSCODE_FAILED');
    }

    private function log(int $id,string $message): void {
        $line=gmdate('c').' replay='.$id.' '.preg_replace('/[\r\n]+/',' ',substr($message,0,1000)).PHP_EOL;
        @file_put_contents(rtrim($this->privateRoot,'/\\').DIRECTORY_SEPARATOR.'processing.log',$line,FILE_APPEND|LOCK_EX);
    }
}
