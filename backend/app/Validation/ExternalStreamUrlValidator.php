<?php
declare(strict_types=1);
namespace Chbp\Validation;
final class ExternalStreamUrlValidator {
    public static function error(string $url,bool $resolveDns=true):?string {
        if(!filter_var($url,FILTER_VALIDATE_URL))return 'URL invalide.';$parts=parse_url($url);$scheme=strtolower((string)($parts['scheme']??''));$host=strtolower((string)($parts['host']??''));
        if($scheme!=='https')return 'Seuls les flux HTTPS sont autorisés.';if(!str_ends_with(strtolower((string)($parts['path']??'')),'.m3u8'))return 'Le flux doit être un manifeste HLS .m3u8.';
        if($host===''||in_array($host,['localhost','0.0.0.0'],true)||str_ends_with($host,'.local'))return 'Les adresses locales sont interdites.';$ips=filter_var($host,FILTER_VALIDATE_IP)?[$host]:($resolveDns?(gethostbynamel($host)?:[]):[]);if($resolveDns&&!$ips)return 'Le domaine du flux ne peut pas être résolu.';foreach($ips as $ip)if(!filter_var($ip,FILTER_VALIDATE_IP,FILTER_FLAG_NO_PRIV_RANGE|FILTER_FLAG_NO_RES_RANGE))return 'Les adresses privées ou réservées sont interdites.';return null;
    }
}
