<?php
declare(strict_types=1);
namespace Chbp\Controllers;

use Chbp\Repositories\AppReleaseRepository;
use Chbp\Services\AppReleaseStorage;
use Chbp\Support\Response;
use PDO;

final class AppReleasePublicController {
    private AppReleaseRepository $releases;
    private AppReleaseStorage $storage;
    public function __construct(PDO $db,array $config) {
        $this->releases=new AppReleaseRepository($db);
        $settings=$config['app_releases'];
        $this->storage=new AppReleaseStorage($settings['private_root'],$settings['staging_root'],$settings['public_root']);
    }

    public function page(int $tenant):never {
        $latest=['android'=>$this->releases->latest($tenant,'android'),'windows'=>$this->releases->latest($tenant,'windows')];
        $history=$this->releases->history($tenant);
        foreach($latest as &$item){if($item!==null)$item['available']=$this->storage->available($item);}unset($item);
        foreach($history as &$item){$full=$this->releases->find($tenant,(int)$item['id']);$item['available']=$full!==null&&$this->storage->available($full);}unset($item);
        header('Cache-Control: public, max-age=60');
        Response::view('public/app_downloads',compact('latest','history'));
    }

    public function latest(int $tenant):never {
        $data=[];
        foreach(['android','windows'] as $platform){$item=$this->releases->latest($tenant,$platform);$data[$platform]=$item&&$this->storage->available($item)?$this->summary($item):null;}
        header('Cache-Control: public, max-age=60');Response::json($data);
    }

    public function download(int $tenant,string $platform,?int $id,bool $head):never {
        if(!in_array($platform,['android','windows'],true))Response::view('errors/404',[],404);
        $item=$id===null?$this->releases->latest($tenant,$platform):$this->releases->find($tenant,$id);
        if(!$item||$item['platform']!==$platform||$item['status']!=='published')Response::view('errors/404',[],404);
        try{$path=$this->storage->path((string)$item['storage_key']);}
        catch(\Throwable){error_log('SmartDTM release missing id='.(int)$item['id']);Response::view('errors/404',[],404);}
        $size=filesize($path);
        if($size===false||$size!==(int)$item['file_size']){error_log('SmartDTM release size mismatch id='.(int)$item['id']);Response::view('errors/404',[],404);}
        $start=0;$end=$size-1;$partial=false;
        $range=(string)($_SERVER['HTTP_RANGE']??'');
        if($range!==''){
            if(!preg_match('/^bytes=(\d*)-(\d*)$/D',$range,$m)||($m[1]===''&&$m[2]===''))$this->rangeError($size);
            if($m[1]===''){$suffix=(int)$m[2];if($suffix<1)$this->rangeError($size);$start=max(0,$size-$suffix);}
            else {$start=(int)$m[1];if($m[2]!=='')$end=(int)$m[2];}
            if($start>=$size||$end<$start)$this->rangeError($size);
            $end=min($end,$size-1);$partial=true;
        }
        $handle=fopen($path,'rb');if($handle===false)Response::view('errors/404',[],404);
        $length=$end-$start+1;
        header('Content-Type: '.($platform==='android'?'application/vnd.android.package-archive':'application/octet-stream'));
        header('Content-Disposition: attachment; filename="'.(string)$item['file_name'].'"');
        header('Content-Length: '.$length);header('Accept-Ranges: bytes');
        header('ETag: "'.(string)$item['sha256'].'"');
        header('Cache-Control: '.($id===null?'public, max-age=60':'public, max-age=31536000, immutable'));
        if($partial){http_response_code(206);header('Content-Range: bytes '.$start.'-'.$end.'/'.$size);}else http_response_code(200);
        if($head){fclose($handle);exit;}
        if($start>0)fseek($handle,$start);
        $remaining=$length;$complete=true;
        while($remaining>0){
            $chunk=fread($handle,min(1048576,$remaining));
            if($chunk===false||$chunk===''){$complete=false;break;}
            echo $chunk;$remaining-=strlen($chunk);
            if(connection_aborted()){$complete=false;break;}
            flush();
        }
        fclose($handle);
        if($complete&&$remaining===0&&!$partial){try{$this->releases->recordCompletedTransfer($tenant,(int)$item['id']);}catch(\Throwable $e){error_log('SmartDTM release transfer counter failed: '.get_debug_type($e));}}
        exit;
    }

    private function summary(array $item):array {
        return ['platform'=>$item['platform'],'version_name'=>$item['version_name'],'build_number'=>(int)$item['build_number'],'release_notes'=>$item['release_notes'],'minimum_os_version'=>$item['minimum_os_version'],'file_size'=>(int)$item['file_size'],'sha256'=>$item['sha256'],'published_at'=>$item['published_at'],'download_url'=>'https://eglisedtm.org/download/'.$item['platform'].'/latest'];
    }
    private function rangeError(int $size):never {http_response_code(416);header('Content-Range: bytes */'.$size);header('Content-Length: 0');exit;}
}
