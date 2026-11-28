<?php
declare(strict_types=1);
namespace Chbp\Services;

final class HostedMediaPolicy {
    public function __construct(private string $siteUrl, private string $publicRoot) {}

    public function type(string $url, int $tenant): ?string {
        if(str_starts_with($url,'uploads/replays/'))$url='/'.$url;
        $parts=parse_url($url);
        if(!is_array($parts) || isset($parts['query']) || isset($parts['fragment']))return null;
        $path=(string)($parts['path']??'');
        $type=str_ends_with(strtolower($path),'.mp4')?'mp4':(str_ends_with(strtolower($path),'.m3u8')?'hls':null);
        if($type===null || str_contains(rawurldecode($path),'..'))return null;
        if(str_starts_with($url,'/')){
            return preg_match('#^/uploads/replays/'.preg_quote((string)$tenant,'#').'/[0-9]{4}/[0-9]{2}/[a-f0-9]{40}\.mp4$#D',$path)?'mp4':null;
        }
        $site=parse_url($this->siteUrl);
        if(!is_array($site)||($site['scheme']??'')!=='https'||empty($site['host']))return null;
        if(($parts['scheme']??'')!=='https'||strtolower((string)($parts['host']??''))!==strtolower((string)$site['host'])||isset($parts['user'])||isset($parts['pass'])||isset($parts['port']))return null;
        if(preg_match('#^/uploads/replays/([0-9]+)/#D',$path,$match)&&((int)$match[1]!==$tenant))return null;
        return $type;
    }

    public function verified(string $url, int $tenant): bool {
        if(str_starts_with($url,'uploads/replays/'))$url='/'.$url;
        $type=$this->type($url,$tenant);
        if($type===null)return false;
        if(str_starts_with($url,'/')){
            $file=$this->publicRoot.str_replace('/',DIRECTORY_SEPARATOR,$url);
            return is_file($file)&&is_readable($file)&&filesize($file)>0;
        }
        if(!function_exists('curl_init'))return false;
        $handle=curl_init($url);
        if($handle===false)return false;
        curl_setopt_array($handle,[CURLOPT_NOBODY=>true,CURLOPT_RETURNTRANSFER=>true,CURLOPT_FOLLOWLOCATION=>false,CURLOPT_CONNECTTIMEOUT=>3,CURLOPT_TIMEOUT=>6,CURLOPT_PROTOCOLS=>CURLPROTO_HTTPS]);
        try{
            $result=curl_exec($handle);
            $status=(int)curl_getinfo($handle,CURLINFO_RESPONSE_CODE);
            $mime=strtolower(trim(explode(';',(string)curl_getinfo($handle,CURLINFO_CONTENT_TYPE))[0]));
            return $result!==false && in_array($status,[200,206],true) && in_array($mime,$type==='mp4'?['video/mp4','application/mp4']:['application/vnd.apple.mpegurl','application/x-mpegurl'],true);
        }finally{curl_close($handle);}
    }
}
