<?php
declare(strict_types=1);
namespace Chbp\Support;
final class Pagination {
    public static function from(array $query,array $sorts):array {$page=max(1,(int)($query['page']??1));$per=max(1,min(100,(int)($query['per_page']??20)));$requestedSort=(string)($query['sort']??'id');$sort=in_array($requestedSort,$sorts,true)?$requestedSort:'id';$direction=strtolower($query['direction']??'desc')==='asc'?'ASC':'DESC';return compact('page','per','sort','direction')+['offset'=>($page-1)*$per];}
}
