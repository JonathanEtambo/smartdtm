<?php
declare(strict_types=1);
namespace Chbp\Support;
final class Flash {
    public static function set(string $type,string $message):void {$_SESSION['_flash']=['type'=>$type,'message'=>$message];}
    public static function pull():?array {$value=$_SESSION['_flash']??null;unset($_SESSION['_flash']);return $value;}
}
