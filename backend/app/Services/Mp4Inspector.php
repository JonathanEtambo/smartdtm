<?php
declare(strict_types=1);
namespace Chbp\Services;

/** Bounded ISO BMFF inspection. This is not a decoder or a proof of playback. */
final class Mp4Inspector {
    public function inspect(string $path):array {
        $size=filesize($path);
        if($size===false||$size<32)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
        $file=fopen($path,'rb');if($file===false)throw new \RuntimeException('MP4_UNREADABLE');
        try {
            $top=$this->boxes($file,0,$size);
            $ftyp=$this->one($top,'ftyp');$moov=$this->one($top,'moov');$mdat=$this->one($top,'mdat');
            if($ftyp===null||$moov===null||$mdat===null||$mdat[1]-$mdat[0]<8)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
            $brand=$this->read($file,$ftyp[0],min(16,$ftyp[1]-$ftyp[0]));
            if(strlen($brand)<8||!preg_match('/^[A-Za-z0-9 ]{4}$/D',substr($brand,0,4)))throw new \RuntimeException('MP4_STRUCTURE_INVALID');
            $tracks=$this->boxes($file,$moov[0],$moov[1]);$video=false;$audio=false;$sampleBytes=0;
            foreach($tracks as [$start,$end,$type]){
                if($type!=='trak')continue;
                $trak=$this->boxes($file,$start,$end);$mdia=$this->one($trak,'mdia');if($mdia===null)continue;
                $media=$this->boxes($file,$mdia[0],$mdia[1]);$hdlr=$this->one($media,'hdlr');$minf=$this->one($media,'minf');
                if($hdlr===null||$minf===null)continue;
                $handler=$this->read($file,$hdlr[0]+8,4);
                if(!in_array($handler,['vide','soun'],true))continue;
                $mediaInfo=$this->boxes($file,$minf[0],$minf[1]);$stbl=$this->one($mediaInfo,'stbl');if($stbl===null)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
                $sampleTable=$this->boxes($file,$stbl[0],$stbl[1]);$stsd=$this->one($sampleTable,'stsd');$stsz=$this->one($sampleTable,'stsz');
                if($stsd===null||$stsz===null||$stsd[1]-$stsd[0]<8||$stsz[1]-$stsz[0]<12)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
                $sampleCount=$this->u32($this->read($file,$stsz[0]+8,4));
                if($sampleCount<1)throw new \RuntimeException('MP4_NO_MEDIA_SAMPLES');
                $sampleBytes+=$this->sampleBytes($file,$stsz,$sampleCount);
                $count=$this->u32($this->read($file,$stsd[0]+4,4));
                if($count!==1)throw new \RuntimeException('MP4_CODEC_UNCONFIRMED');
                $entryStart=$stsd[0]+8;$entry=$this->boxAt($file,$entryStart,$stsd[1]);
                if($entry===null||$entry[1]!==$stsd[1])throw new \RuntimeException('MP4_STRUCTURE_INVALID');
                if($handler==='vide'){
                    if($video||$entry[2]!=='avc1')throw new \RuntimeException('MP4_CODEC_UNSUPPORTED');
                    $children=$this->boxes($file,$entry[0]+78,$entry[1]);
                    $avcc=$this->one($children,'avcC');
                    if($avcc===null||$avcc[1]-$avcc[0]<7||ord($this->read($file,$avcc[0],1))!==1)throw new \RuntimeException('MP4_CODEC_UNCONFIRMED');
                    $video=true;
                }else{
                    if($audio||$entry[2]!=='mp4a')throw new \RuntimeException('MP4_CODEC_UNSUPPORTED');
                    $children=$this->boxes($file,$entry[0]+28,$entry[1]);$esds=$this->one($children,'esds');
                    if($esds===null)throw new \RuntimeException('MP4_CODEC_UNCONFIRMED');
                    $payload=$this->read($file,$esds[0],min(4096,$esds[1]-$esds[0]));
                    if(!$this->aacDescriptor($payload))throw new \RuntimeException('MP4_CODEC_UNCONFIRMED');
                    $audio=true;
                }
            }
            if(!$video)throw new \RuntimeException('MP4_NO_VIDEO');
            $mdatBytes=0;foreach($top as [$start,$end,$type])if($type==='mdat')$mdatBytes+=$end-$start;
            if($sampleBytes<1||$sampleBytes>$mdatBytes)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
            return ['bytes'=>$size,'sha256'=>hash_file('sha256',$path),'video'=>'avc1','audio'=>$audio?'mp4a':null];
        } finally {fclose($file);}
    }
    private function boxes($file,int $start,int $end):array {
        if($start>$end)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
        $result=[];$offset=$start;
        while($offset<$end){
            $box=$this->boxAt($file,$offset,$end);if($box===null)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
            $result[]=[$box[0],$box[1],$box[2]];$offset=$box[3];
            if(count($result)>10000)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
        }
        return $result;
    }
    private function boxAt($file,int $offset,int $end):?array {
        if($end-$offset<8)return null;
        $header=$this->read($file,$offset,8);$length=$this->u32(substr($header,0,4));$type=substr($header,4,4);$head=8;
        if($length===1){if($end-$offset<16)return null;$parts=unpack('Nhi/Nlo',$this->read($file,$offset+8,8));$length=$parts['hi']*4294967296+$parts['lo'];$head=16;}
        elseif($length===0)$length=$end-$offset;
        if($length<$head||$length>$end-$offset||!preg_match('/^[A-Za-z0-9 ]{4}$/D',$type))return null;
        return [$offset+$head,$offset+$length,$type,$offset+$length];
    }
    private function read($file,int $offset,int $bytes):string {if($bytes<0||fseek($file,$offset)!==0)throw new \RuntimeException('MP4_STRUCTURE_INVALID');$data=fread($file,$bytes);if(!is_string($data)||strlen($data)!==$bytes)throw new \RuntimeException('MP4_STRUCTURE_INVALID');return $data;}
    private function u32(string $bytes):int {if(strlen($bytes)!==4)throw new \RuntimeException('MP4_STRUCTURE_INVALID');return (int)unpack('N',$bytes)[1];}
    private function one(array $boxes,string $type):?array {foreach($boxes as $box)if($box[2]===$type)return $box;return null;}
    private function aacDescriptor(string $data):bool {
        $length=strlen($data);
        for($i=4;$i<$length-3;$i++){
            if(ord($data[$i])!==4)continue;
            $cursor=$i+1;$size=$this->descriptorLength($data,$cursor);
            if($size===null||$size<13||$cursor+$size>$length||ord($data[$cursor])!==0x40)continue;
            $end=$cursor+$size;
            for($j=$cursor+13;$j<$end-2;$j++){
                if(ord($data[$j])!==5)continue;
                $config=$j+1;$configSize=$this->descriptorLength($data,$config);
                if($configSize===null||$configSize<2||$config+$configSize>$end)continue;
                $profile=ord($data[$config])>>3;
                if(in_array($profile,[2,5,29],true))return true;
            }
        }
        return false;
    }
    private function descriptorLength(string $data,int &$cursor):?int {
        $size=0;
        for($n=0;$n<4;$n++){
            if($cursor>=strlen($data))return null;
            $byte=ord($data[$cursor++]);$size=($size<<7)|($byte&0x7f);
            if(($byte&0x80)===0)return $size;
        }
        return null;
    }
    private function sampleBytes($file,array $stsz,int $count):int {
        if($count>500000)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
        $fixed=$this->u32($this->read($file,$stsz[0]+4,4));
        if($fixed>0)return $fixed*$count;
        if($stsz[1]-$stsz[0]<12+$count*4)throw new \RuntimeException('MP4_STRUCTURE_INVALID');
        $total=0;$cursor=$stsz[0]+12;
        for($remaining=$count;$remaining>0;){
            $batch=min($remaining,1024);$bytes=$this->read($file,$cursor,$batch*4);$values=unpack('N*',$bytes);
            foreach($values as $value)$total+=(int)$value;
            $cursor+=$batch*4;$remaining-=$batch;
        }
        return $total;
    }
}
