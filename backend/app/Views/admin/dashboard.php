<?php
use Chbp\Middleware\Permission;
$title='Tableau de bord — SmartDTM';
$extraStylesheet='/assets/smartdtm-admin-overview.css';
require dirname(__DIR__).'/layouts/header.php';
$h=static fn(mixed $v):string=>htmlspecialchars((string)$v,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8');
$metric=static fn(string $key):string=>($stats[$key]??null)===null?'—':number_format((int)$stats[$key],0,',',' ');
$tiles=[
 ['label'=>'Vidéos publiées en base','value'=>'videos','icon'=>'▶','tone'=>'blue'],
 ['label'=>'Vidéos en préparation','value'=>'processing','icon'=>'◌','tone'=>'gold'],
 ['label'=>'Playlists publiées','value'=>'playlists','icon'=>'▤','tone'=>'blue'],
 ['label'=>'Programmes à venir','value'=>'programs','icon'=>'▦','tone'=>'gold'],
 ['label'=>'Annonces actives','value'=>'announcements','icon'=>'✦','tone'=>'blue'],
 ['label'=>'Pensées actives','value'=>'thoughts','icon'=>'✧','tone'=>'gold'],
 ['label'=>'Membres My DTM actifs','value'=>'members','icon'=>'♙','tone'=>'blue'],
 ['label'=>'Auteurs autorisés','value'=>'publishers','icon'=>'✎','tone'=>'gold'],
];
?>
<section class="studio-hero" aria-labelledby="studio-title"><div class="studio-hero-copy"><p class="studio-kicker">SMARTDTM · VOTRE ÉGLISE</p><h1 id="studio-title">Bienvenue dans votre espace de publication.</h1><p>Les contenus de <?=$h($stats['church_name']??'votre église')?>, réunis au même endroit.</p><div class="studio-hero-actions"><?php if(Permission::allows('replays.manage')):?><a class="button" href="/admin/replays/create">Publier une vidéo</a><?php endif;?><?php if(Permission::allows('client.content')):?><a class="button studio-outline" href="/admin/client/announcements">Publier une annonce</a><?php endif;?></div></div><div class="studio-hero-mark" aria-hidden="true"><img src="<?=$h(CHBP_BRAND_LOGO)?>" alt=""></div></section>
<div class="studio-section-head"><div><p class="crumb">Vue d’ensemble</p><h2>Contenus et communauté</h2></div><p>Comptages en base pour l’église configurée. « — » indique une donnée indisponible.</p></div>
<section class="studio-metrics" aria-label="Statistiques SmartDTM"><?php foreach($tiles as $tile):?><article class="studio-metric studio-metric-<?=$tile['tone']?>"><span class="studio-metric-icon" aria-hidden="true"><?=$tile['icon']?></span><strong><?=$metric($tile['value'])?></strong><span><?=$h($tile['label'])?></span></article><?php endforeach;?></section>
<div class="studio-columns studio-dashboard-bottom"><section class="studio-panel"><div class="studio-panel-head"><span class="studio-step">01</span><div><h2>Publier et organiser</h2><p>Accédez directement aux espaces que votre compte est autorisé à gérer.</p></div></div><div class="studio-shortcuts"><?php if(Permission::allows('replays.manage')):?><a href="/admin/replays"><span>▶</span><strong>Vidéos</strong><small>Publication et statut</small></a><a href="/admin/vod-playlists"><span>▤</span><strong>Playlists</strong><small>Organisation des vidéos</small></a><?php endif;?><?php if(Permission::allows('programs.manage')):?><a href="/admin/programs"><span>▦</span><strong>Programmes</strong><small>Prochains rendez-vous</small></a><?php endif;?><?php if(Permission::allows('client.content')):?><a href="/admin/client/announcements"><span>✦</span><strong>Annonces</strong><small>Informations à la une</small></a><?php endif;?></div></section>
<section class="studio-panel"><div class="studio-panel-head"><span class="studio-step">02</span><div><h2>Comptes et pensées</h2><p>Les comptes fidèles My DTM et les comptes administrateurs ont des accès différents.</p></div></div><p>Un pasteur ou un responsable publie depuis son propre compte My DTM après autorisation explicite.</p><?php if(Permission::allows('client.private')):?><a class="button" href="/admin/client/thought-auth">Ajouter un membre My DTM</a><?php else:?><p class="studio-empty">Demandez à un administrateur de l’église de créer le membre et d’activer son droit de publication.</p><?php endif;?><?php if(Permission::allows('users.manage')):?><p><a href="/admin/users">Gérer les administrateurs</a></p><?php endif;?></section></div>
<p class="studio-data-note">Les chiffres des vidéos et playlists reflètent leurs états enregistrés en base. La lecture d’un fichier et sa disponibilité réseau se vérifient séparément.</p>
<?php require dirname(__DIR__).'/layouts/footer.php'; ?>
