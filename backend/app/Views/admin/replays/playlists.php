<?php
$title='Playlists VOD SmartDTM';
require dirname(__DIR__,2).'/layouts/header.php';
$h=static fn(mixed $v):string=>htmlspecialchars((string)$v,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8');
?>
<p class="crumb">Administration / Vidéos / Playlists</p>
<div class="page-head vod-admin-heading"><div><h1>Playlists vidéo</h1><p class="muted">Organisez les rediffusions de votre église.</p></div><div class="vod-admin-actions"><a class="button secondary" href="/admin/replays/create">Publier une vidéo</a><?php if($item):?><a class="button vod-admin-create" href="/admin/vod-playlists">Nouvelle playlist</a><?php else:?><button class="button vod-admin-create" type="button" id="open-playlist-dialog">+ Créer une playlist</button><?php endif;?></div></div>
<section class="vod-admin-grid" aria-label="Playlists existantes">
<?php foreach($playlists as $playlist):?>
<article class="vod-admin-card">
  <a class="vod-admin-cover" href="/admin/vod-playlists/<?=(int)$playlist['id']?>" aria-label="Ouvrir <?=$h($playlist['title'])?>">
  <?php if(!empty($playlist['thumbnail'])):?><img src="<?=$h($playlist['thumbnail'])?>" alt="" loading="lazy"><?php else:?><img src="<?=$h(CHBP_BRAND_LOGO)?>" alt="" class="vod-admin-brand-cover"><?php endif;?>
  </a>
  <div class="vod-admin-body"><small><?=$h($playlist['status'])?> · <?=(int)$playlist['readable_count']?> vidéo(s) lisible(s) / <?=(int)$playlist['associated_count']?> associée(s)</small><h2><?=$h($playlist['title'])?></h2><p><?=$h($playlist['description']??'')?></p>
  <div class="vod-admin-actions"><a class="button" href="/admin/vod-playlists/<?=(int)$playlist['id']?>">Ouvrir la playlist</a><a class="vod-admin-edit-link" href="/admin/vod-playlists?edit=<?=(int)$playlist['id']?>">Modifier</a></div></div>
</article>
<?php endforeach;?>
<?php if(!$playlists):?><div class="vod-admin-empty"><strong>Votre bibliothèque est prête.</strong><p>Créez une playlist, puis ajoutez ses vidéos depuis sa page.</p></div><?php endif;?>
</section>
<dialog class="vod-admin-dialog" id="playlist-dialog" aria-labelledby="playlist-dialog-title">
  <div class="vod-admin-dialog-head"><div><p class="eyebrow">Bibliothèque SmartDTM</p><h2 id="playlist-dialog-title"><?=$item?'Modifier la playlist':'Créer une playlist'?></h2></div><button type="button" class="vod-dialog-close" id="close-playlist-dialog" aria-label="Fermer">×</button></div>
  <form method="post" action="/admin/vod-playlists" class="admin-form"><?=Chbp\Security\Csrf::field()?>
    <input type="hidden" name="id" value="<?=(int)($item['id']??0)?>">
    <?php foreach($selected as $link):$replay=(int)$link['replay_id'];?><input type="hidden" name="replay_ids[]" value="<?=$replay?>"><input type="hidden" name="replay_order[<?=$replay?>]" value="<?=(int)$link['display_order']?>"><?php endforeach;?>
    <label>Nom<input name="title" required maxlength="190" value="<?=$h($item['title']??'')?>" placeholder="Ex. Enseignements du dimanche"></label>
    <label>Description<textarea name="description" rows="3" maxlength="2000" placeholder="Présentez cette playlist en quelques mots"><?=$h($item['description']??'')?></textarea></label>
    <label>Couverture HTTPS (facultative)<input name="thumbnail" type="url" value="<?=$h($item['thumbnail']??'')?>" placeholder="https://..."></label>
    <div class="vod-dialog-fields"><label>Statut<select name="status"><?php foreach(['draft'=>'Brouillon','published'=>'Publié','disabled'=>'Masqué'] as $value=>$label):?><option value="<?=$value?>" <?=($item['status']??'draft')===$value?'selected':''?>><?=$label?></option><?php endforeach;?></select></label><label>Ordre d’affichage<input name="display_order" type="number" min="-999" max="999" value="<?=(int)($item['display_order']??0)?>"></label></div>
    <p class="muted">Vous pourrez ajouter les vidéos après avoir ouvert la playlist.</p>
    <div class="vod-dialog-actions"><button type="button" class="button secondary" id="cancel-playlist-dialog">Annuler</button><button type="submit"><?=$item?'Enregistrer les modifications':'Créer la playlist'?></button></div>
  </form>
</dialog>
<script>
(()=>{const dialog=document.getElementById('playlist-dialog');const open=()=>dialog.showModal();const close=()=>{dialog.close();<?php if($item):?>location.href='/admin/vod-playlists';<?php endif;?>};<?php if($item):?>open();<?php else:?>document.getElementById('open-playlist-dialog').addEventListener('click',open);<?php endif;?>document.getElementById('close-playlist-dialog').addEventListener('click',close);document.getElementById('cancel-playlist-dialog').addEventListener('click',close);dialog.addEventListener('click',event=>{if(event.target===dialog)close()})})();
</script>
<?php require dirname(__DIR__,2).'/layouts/footer.php';?>
