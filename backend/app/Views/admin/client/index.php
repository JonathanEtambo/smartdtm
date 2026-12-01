<?php
use Chbp\Security\Csrf;
$labels=['announcements'=>'Annonces','playlists'=>'Playlists','contact'=>'Contact de l’église','prayers'=>'Demandes de prière','methods'=>'Méthodes de versement','donations'=>'Contributions'];
$title=$labels[$section]??'Administration';
if($section==='announcements')$extraStylesheet='/assets/announcement-editor.css';
require dirname(__DIR__,2).'/layouts/header.php';
$h=static fn(mixed $v):string=>htmlspecialchars((string)$v,ENT_QUOTES,'UTF-8');
$value=static fn(string $key):string=>$h($item[$key]??'');
?>
<?php if($section!=='announcements'): ?><p class="crumb">Administration / <?=$h($title)?></p><h1><?=$h($title)?></h1><?php endif; ?>
<?php if($section==='announcements'): ?>
<div class="announcement-page">
<div class="announcement-heading"><div><p class="crumb">Administration / Annonces</p><h1><?=$item?'Modifier l’annonce':'Publier une annonce'?></h1><p>Rédigez une information claire pour la page d’accueil et l’application SmartDTM.</p></div><?php if($item):?><a class="button secondary" href="/admin/client/announcements">Nouvelle annonce</a><?php endif;?></div>
<form class="announcement-editor" method="post" enctype="multipart/form-data" action="/admin/client/announcements<?=$item?'/'.(int)$item['id']:''?>"><?=Csrf::field()?>
<div class="announcement-editor-main">
<fieldset class="announcement-group"><legend><span>01</span> Le message</legend><p class="announcement-help">Le titre et la description apparaissent dans « À la une ».</p>
<label for="announcement-title">Titre <span class="required">*</span></label><input id="announcement-title" name="title" required maxlength="190" value="<?=$value('title')?>" placeholder="Ex. Soirée de prière et d’adoration">
<label for="announcement-description">Description <span class="required">*</span></label><textarea id="announcement-description" name="description" required maxlength="5000" rows="6" placeholder="Présentez le lieu, la date et les informations utiles."><?=$value('description')?></textarea><small>La description complète reste consultable dans l’application.</small>
<label for="announcement-category">Catégorie</label><input id="announcement-category" name="category" maxlength="80" value="<?=$value('category')?>" placeholder="Ex. Vie de l’église">
</fieldset>
<fieldset class="announcement-group"><legend><span>02</span> Visuel et lien</legend><p class="announcement-help">Ajoutez une image pour mettre l’annonce en valeur. Le lien est facultatif.</p>
<label for="announcement-image">Image <small>PNG, JPG ou WebP</small></label><input id="announcement-image" type="file" name="image" accept="image/png,image/jpeg,image/webp"><input type="hidden" name="image_url" value="<?=$value('image_url')?>">
<?php if(!empty($item['image_url'])):?><div class="announcement-current-image"><img src="<?=$value('image_url')?>" alt="Image actuelle de l’annonce"><span>Image actuelle</span></div><?php endif;?>
<label for="announcement-action">Lien d’action <small>facultatif</small></label><input id="announcement-action" name="action_url" maxlength="2048" value="<?=$value('action_url')?>" placeholder="https://… ou /videos/…"><small>Une URL HTTPS ou un chemin interne SmartDTM.</small>
</fieldset>
</div>
<div class="announcement-editor-side" aria-label="Paramètres de publication"><fieldset class="announcement-group"><legend><span>03</span> Publication</legend><p class="announcement-help">Choisissez quand l’annonce apparaît et son état.</p>
<label for="announcement-status">État</label><select id="announcement-status" name="status"><?php foreach(['draft'=>'Brouillon','published'=>'Publiée','disabled'=>'Désactivée'] as $key=>$label):?><option value="<?=$key?>" <?=($item['status']??'draft')===$key?'selected':''?>><?=$label?></option><?php endforeach;?></select>
<label for="announcement-start">Début <small>UTC</small></label><input id="announcement-start" type="datetime-local" name="starts_at" required value="<?=$h(isset($item['starts_at'])?str_replace(' ','T',substr((string)$item['starts_at'],0,16)):gmdate('Y-m-d\TH:i'))?>">
<label for="announcement-end">Fin <small>UTC · facultatif</small></label><input id="announcement-end" type="datetime-local" name="ends_at" value="<?=$h(isset($item['ends_at'])?str_replace(' ','T',substr((string)$item['ends_at'],0,16)):'')?>">
<label for="announcement-order">Ordre d’affichage</label><input id="announcement-order" type="number" name="display_order" min="-999" max="999" value="<?=$h($item['display_order']??0)?>"><small>Les annonces prioritaires peuvent être placées en premier.</small>
</fieldset><div class="announcement-save"><button type="submit"><?=$item?'Enregistrer les modifications':'Enregistrer l’annonce'?></button><p>Vous pouvez conserver un brouillon avant publication.</p></div></div>
</form></div>
<?php elseif($section==='playlists'): ?>
<section class="panel"><h2><?=$item?'Modifier la playlist':'Nouvelle playlist'?></h2>
<form class="admin-form" method="post" action="/admin/client/playlists<?=$item?'/'.(int)$item['id']:''?>"><?=Csrf::field()?>
<label>Nom<input name="title" required maxlength="190" value="<?=$value('title')?>"></label>
<label>Description<textarea name="description" maxlength="2000" rows="3"><?=$value('description')?></textarea></label>
<label>Ordre<input type="number" name="display_order" min="-999" max="999" value="<?=$h($item['display_order']??0)?>"></label>
<label>État<select name="status"><?php foreach(['draft'=>'Brouillon','published'=>'Publiée','disabled'=>'Désactivée'] as $key=>$label):?><option value="<?=$key?>" <?=($item['status']??'draft')===$key?'selected':''?>><?=$label?></option><?php endforeach;?></select></label>
<label>Vidéos de cette église (sélection multiple)<select name="video_ids[]" multiple size="12"><?php foreach($videos as $video):?><option value="<?=(int)$video['id']?>" <?=in_array((int)$video['id'],$selected,true)?'selected':''?>><?=$h($video['title'].' · '.$video['channel_name'])?></option><?php endforeach;?></select></label>
<p class="muted">Seules les vidéos publiques et intégrables du catalogue existant sont proposées. Aucune vidéo n’est copiée.</p>
<button>Enregistrer</button><?php if($item):?><a href="/admin/client/playlists">Nouvelle playlist</a><?php endif;?>
</form></section>
<?php elseif($section==='contact'): ?>
<section class="panel"><h2>Informations publiques de l’église</h2>
<form class="admin-form" method="post" action="/admin/client/contact"><?=Csrf::field()?>
<label>Nom officiel<input name="name" required maxlength="190" value="<?=$h($contact['name']??'')?>"></label>
<label>Description<textarea name="description" maxlength="2000" rows="4"><?=$h($contact['description']??'')?></textarea></label>
<label>Logo public HTTPS<input type="url" name="logo" maxlength="2048" value="<?=$h($contact['logo']??'')?>"></label>
<label>Adresse<textarea name="address" maxlength="1000" rows="3"><?=$h($contact['address']??'')?></textarea></label>
<label>Téléphone<input name="phone" maxlength="40" value="<?=$h($contact['phone']??'')?>"></label>
<label>E-mail<input type="email" name="email" maxlength="255" value="<?=$h($contact['email']??'')?>"></label>
<label>Horaires<input name="hours" maxlength="255" value="<?=$h($contact['hours']??'')?>"></label>
<label>Site officiel HTTPS<input type="url" name="website" maxlength="2048" value="<?=$h($contact['website']??'')?>"></label>
<button>Enregistrer</button></form></section>
<?php elseif($section==='methods'): ?>
<section class="panel"><h2><?=$item?'Modifier la méthode':'Nouvelle méthode de versement'?></h2>
<p>Ces coordonnées sont informatives. Aucun paiement intégré ni validation automatique n’est activé.</p>
<form class="admin-form" method="post" action="/admin/client/methods<?=$item?'/'.(int)$item['id']:''?>"><?=Csrf::field()?>
<label>Nom de la méthode<input name="label" required maxlength="120" value="<?=$value('label')?>"></label>
<label>Instructions vérifiées<textarea name="instructions" required maxlength="2000" rows="4"><?=$value('instructions')?></textarea></label>
<label>Devise<select name="currency"><?php foreach(['CDF','USD'] as $currency):?><option value="<?=$currency?>" <?=($item['currency']??'CDF')===$currency?'selected':''?>><?=$currency?></option><?php endforeach;?></select></label>
<label><input type="checkbox" name="is_verified" value="1" <?=!empty($item['is_verified'])?'checked':''?>> Coordonnées vérifiées par l’église</label>
<label><input type="checkbox" name="is_active" value="1" <?=!empty($item['is_active'])?'checked':''?>> Visible dans l’application</label>
<button>Enregistrer</button><?php if($item):?><a href="/admin/client/methods">Nouvelle méthode</a><?php endif;?>
</form></section>
<?php elseif($section==='donations'): ?><p>Aucun paiement intégré n’est activé. Les transactions sont uniquement consultables après intégration d’un prestataire validé.</p><p><a href="/admin/client/donations/export?<?=http_build_query($_GET)?>">Exporter le rapport CSV</a></p><?php endif;?>
<?php if($section!=='contact'): ?>
<section class="panel"><h2>Éléments enregistrés</h2>
<?php if(!$items):?><p>Aucun élément.</p><?php else:?>
<div class="table-wrap"><table class="admin-table"><thead><tr><th>ID</th><th>Information</th><th>État</th><th>Date</th><th>Actions</th></tr></thead><tbody>
<?php foreach($items as $row):?><tr><td><?=(int)$row['id']?></td><td>
<?php if($section==='prayers'):?><strong>Demande de prière</strong><p><?=$h($row['message'])?></p><?php if(!empty($row['details'])):?><p><?=$h($row['details'])?></p><?php endif;?><small><?=$h(trim(($row['name']??'').' · '.($row['phone']??'').' · '.($row['email']??'')))?></small><br><small><?=$h(!empty($row['confidential_requested'])?'Confidentialité demandée · ':'')?><?=$h(!empty($row['recontact_requested'])?'Recontact demandé':'Aucun recontact demandé')?></small>
<?php elseif($section==='donations'):?><?=$h($row['reference'].' · '.$row['type'].' · '.$row['amount'].' '.$row['currency'])?>
<?php elseif($section==='methods'):?><?=$h($row['label'].' · '.$row['currency'])?>
<?php else:?><?=$h($row['title'])?><?php endif;?></td>
<td><?=$h($row['status']??(!empty($row['is_active'])?'active':'inactive'))?></td><td><?=$h($row['created_at']??'')?></td><td>
<?php if(in_array($section,['announcements','playlists','methods'],true)):?><a href="/admin/client/<?=$section?>/<?=(int)$row['id']?>">Modifier</a>
<form method="post" action="/admin/client/<?=$section?>/<?=(int)$row['id']?>/delete" onsubmit="return confirm('Supprimer cet élément ?')"><?=Csrf::field()?><button>Supprimer</button></form>
<?php elseif($section==='prayers'):?><form method="post" action="/admin/client/prayers/<?=(int)$row['id']?>/status"><?=Csrf::field()?><select name="status"><?php foreach(['new','received','in_prayer','closed'] as $status):?><option value="<?=$status?>" <?=$row['status']===$status?'selected':''?>><?=$status?></option><?php endforeach;?></select><button>Mettre à jour</button></form>
<form method="post" action="/admin/client/prayers/<?=(int)$row['id']?>/delete" onsubmit="return confirm('Supprimer définitivement cette demande ?')"><?=Csrf::field()?><button>Supprimer</button></form><?php endif;?></td></tr><?php endforeach;?></tbody></table></div><?php endif;?></section>
<?php endif;?>
<?php require dirname(__DIR__,2).'/layouts/footer.php';
