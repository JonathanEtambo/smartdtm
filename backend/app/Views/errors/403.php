<?php
use Chbp\Middleware\Permission;
$title='Accès refusé';http_response_code(403);
$path=(string)(parse_url($_SERVER['REQUEST_URI']??'',PHP_URL_PATH)?:'');
$adminUsers=str_starts_with($path,'/admin/users');
?><!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title><?=$title?></title><link rel="stylesheet" href="/assets/admin.css"></head><body class="login"><main class="login-card"><h1>Accès refusé</h1><?php if($adminUsers):?><p>Cette page gère les comptes <strong>administrateurs</strong>. La création d’un pasteur ou d’un responsable se fait parmi les membres My DTM et nécessite un administrateur de l’église.</p><?php if(Permission::allows('client.private')):?><a class="button" href="/admin/client/thought-auth">Gérer les membres My DTM</a><?php endif;?><?php else:?><p>Vous ne disposez pas de l’autorisation nécessaire pour cette action.</p><?php endif;?><a class="button" href="/admin">Retour au tableau de bord</a></main></body></html>
