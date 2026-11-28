<?php
declare(strict_types=1);
namespace Chbp\Validation;

final class Validator {
    public static function email(string $value): bool { return filter_var($value,FILTER_VALIDATE_EMAIL)!==false; }
    public static function password(string $value): bool { return strlen($value)>=8 && preg_match('/[A-Z]/',$value) && preg_match('/[a-z]/',$value) && preg_match('/\d/',$value); }
    public static function url(string $value,array $schemes=['https']): bool { $url=filter_var($value,FILTER_VALIDATE_URL);return $url!==false&&in_array(parse_url($value,PHP_URL_SCHEME),$schemes,true); }
    public static function language(string $value): bool { return in_array($value,['fr','en','ru'],true); }
}
