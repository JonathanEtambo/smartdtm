<?php
declare(strict_types=1);
namespace Chbp\Support;

final class ApiLanguage {
    public static function resolve(array $query,array $supported,string $default):string {
        $supported=array_values(array_filter($supported,static fn(mixed $value):bool=>is_string($value)&&preg_match('/^[a-z]{2}$/D',$value)===1));
        $fallback=in_array($default,$supported,true)?$default:($supported[0]??'fr');
        $requested=$query['language']??null;
        return is_string($requested)&&in_array($requested,$supported,true)?$requested:$fallback;
    }

    public static function validFilter(array $query,array $supported):bool {
        if(!array_key_exists('language',$query))return true;
        $requested=$query['language'];
        return is_string($requested)&&in_array($requested,$supported,true);
    }
}
