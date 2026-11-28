<?php
declare(strict_types=1);
namespace Chbp\Support;

final class SessionScope {
    public static function needsSession(string $uri):bool {
        $path=parse_url($uri,PHP_URL_PATH);
        return is_string($path)&&preg_match('#^/admin(?:/|$)#D',$path)===1;
    }
}
