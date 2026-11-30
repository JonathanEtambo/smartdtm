<?php
declare(strict_types=1);
namespace Chbp\Services;

/** Opaque content pointer. Possession grants no media permission. */
final class ShareLinkService {
    private string $key;
    public function __construct(string $hexKey){
        if(!preg_match('/^[a-f0-9]{64}$/iD',$hexKey))throw new \InvalidArgumentException('SHARE_KEY_NOT_CONFIGURED');
        $this->key=hex2bin($hexKey);
    }
    public function encode(int $tenant,int $id):string {
        if($tenant<1||$id<1)throw new \InvalidArgumentException('SHARE_ID_INVALID');
        $nonce=random_bytes(12);$tag='';$plain=pack('N2',intdiv($id,4294967296),$id%4294967296);
        $cipher=openssl_encrypt($plain,'aes-256-gcm',$this->key,OPENSSL_RAW_DATA,$nonce,$tag,(string)$tenant);
        if($cipher===false)throw new \RuntimeException('SHARE_ENCODE_FAILED');
        return rtrim(strtr(base64_encode($nonce.$cipher.$tag),'+/','-_'),'=');
    }
    public function decode(int $tenant,string $code):?int {
        if($tenant<1||!preg_match('/^[A-Za-z0-9_-]{48}$/D',$code))return null;
        $raw=base64_decode(strtr($code,'-_','+/').str_repeat('=',(4-strlen($code)%4)%4),true);
        if($raw===false||strlen($raw)!==36)return null;
        $plain=openssl_decrypt(substr($raw,12,8),'aes-256-gcm',$this->key,OPENSSL_RAW_DATA,substr($raw,0,12),substr($raw,20,16),(string)$tenant);
        if($plain===false||strlen($plain)!==8)return null;
        $parts=unpack('Nhi/Nlo',$plain);$id=$parts['hi']*4294967296+$parts['lo'];
        return is_int($id)&&$id>0?$id:null;
    }
}
