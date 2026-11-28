<?php
declare(strict_types=1);
// Run from a SmartDTM-only cron/worker. One queued video per invocation.
if(PHP_SAPI!=='cli')exit(1);
$config=require dirname(__DIR__).'/bootstrap/app.php';
if((bool)($config['vod']['direct_mp4']??true)){echo "Direct MP4 mode: video worker disabled\n";exit(0);}
$privateRoot=(string)($config['vod']['private_root']??dirname(__DIR__).'/storage/private/video-intake');
$heartbeat=rtrim($privateRoot,'/\\').DIRECTORY_SEPARATOR.'.video-worker-last-run';
$record=static function(string $state)use($privateRoot,$heartbeat):void {
    if(!is_dir($privateRoot)||!is_writable($privateRoot))return;
    if(file_put_contents($heartbeat,gmdate('Y-m-d\TH:i:s\Z').' '.$state.PHP_EOL,LOCK_EX)===false)
        error_log('SmartDTM video worker heartbeat write failed');
};
try{
    \Chbp\Services\VideoStoragePaths::assertSafe($privateRoot,(string)($config['vod']['public_root']??dirname(__DIR__).'/public'));
    \Chbp\Services\VideoStoragePaths::ensureDirectory($privateRoot,[],0700);
    $record('started');
    $db=\Chbp\Services\Database::connect($config);
    $worker=new \Chbp\Services\VideoProcessor(
        $db,$privateRoot,
        (string)($config['vod']['public_root']??dirname(__DIR__).'/public'),
        (string)($config['vod']['ffprobe_bin']??'ffprobe'),
        (string)($config['vod']['ffmpeg_bin']??'ffmpeg'),
        (int)($config['vod']['transcode_threads']??2),
    );
    $worker->processNext();
    $record($worker->outcome());
    echo match($worker->outcome()){'processed'=>"Processed one queued replay\n",'busy'=>"Another worker holds the lock\n",default=>"No queued replay\n"};
}catch(Throwable $e){$record('failed');error_log('SmartDTM video worker failed: '.get_debug_type($e).' '.$e->getMessage());fwrite(STDERR,"SmartDTM video worker failed; inspect private PHP logs.\n");exit(1);}
