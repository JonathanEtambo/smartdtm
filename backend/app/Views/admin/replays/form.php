<?php $title='Publier une vidéo';require dirname(__DIR__,2).'/layouts/header.php';$h=static fn(mixed $v):string=>htmlspecialchars((string)$v,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8'); ?>
<p class="crumb">Administration / Vidéos / Publier</p>
<div class="page-head"><div><h1>Publier une vidéo</h1><p class="muted">Choisissez un MP4 préparé en H.264 avec audio AAC. Il sera vérifié et publié après son enregistrement.</p></div><a class="button secondary" href="/admin/replays">Toutes les vidéos</a></div>
<?php if($errors):?><div class="alert" role="alert">Corrigez les champs signalés. Aucun fichier n'a été publié.</div><?php endif;?>
<section class="panel"><strong>Limites de l'envoi</strong><p>Application : <?=$h($limits['application'])?> Mo · PHP : <?=$h($limits['php_upload'])?> · Requête : <?=$h($limits['php_post'])?></p></section>
<form id="replay-upload" class="admin-form replay-form" method="post" enctype="multipart/form-data" action="/admin/replays">
<?=Chbp\Security\Csrf::field()?>
<h2>1. Choisir la vidéo</h2>
<label>Fichier original <input type="file" name="video_file" accept=".mp4,video/mp4" required><small id="video-file-info" class="muted">MP4 uniquement.</small><?php if(isset($errors['video_file'])):?><small class="field-error"><?=$h($errors['video_file'])?></small><?php endif;?></label>
<h2>2. Informations</h2>
<label>Titre <input name="title" required maxlength="190" value="<?=$h($item['title']??'')?>"><?php if(isset($errors['title'])):?><small class="field-error"><?=$h($errors['title'])?></small><?php endif;?></label>
<label>Description <textarea name="description" rows="4"><?=$h($item['description']??'')?></textarea></label>
<label>Miniature <input type="file" name="thumbnail_file" accept="image/png,image/jpeg,image/webp"></label>
<label>Playlist <select name="playlist_id"><option value="0">Aucune</option><?php foreach($playlists as $row):?><option value="<?=(int)$row['id']?>"><?=$h($row['title'])?></option><?php endforeach;?></select></label>
<h2>3. Publication</h2>
<label><input type="checkbox" name="rights_confirmed" value="1" required> Je confirme disposer des droits de diffusion de ce fichier.<?php if(isset($errors['rights_confirmed'])):?><small class="field-error"><?=$h($errors['rights_confirmed'])?></small><?php endif;?></label>
<label><input type="checkbox" name="download_allowed" value="1" <?=!empty($item['download_allowed'])?'checked':''?>> Autoriser le téléchargement de cette vidéo originale.<?php if(isset($errors['download_allowed'])):?><small class="field-error"><?=$h($errors['download_allowed'])?></small><?php endif;?></label>
<label><input type="checkbox" name="download_rights_confirmed" value="1" <?=!empty($item['download_rights_confirmed'])?'checked':''?>> Si j’autorise le téléchargement, je confirme en détenir les droits.<?php if(isset($errors['download_rights_confirmed'])):?><small class="field-error"><?=$h($errors['download_rights_confirmed'])?></small><?php endif;?></label>
<progress id="upload-progress" max="100" value="0" hidden style="width:100%"></progress><p id="upload-message" role="status" aria-live="polite"></p>
<div class="actions"><button type="submit">Publier la vidéo</button><a href="/admin/replays">Annuler</a></div>
</form>
<script>
(() => {
  const form=document.getElementById('replay-upload'), file=form.elements.video_file, info=document.getElementById('video-file-info'), progress=document.getElementById('upload-progress'), message=document.getElementById('upload-message');
  file.addEventListener('change',()=>{const selected=file.files[0];info.textContent=selected?`${selected.name} · ${(selected.size/1048576).toFixed(1)} Mo`:'MP4 uniquement.';});
  form.addEventListener('submit',event=>{
    if(!form.reportValidity())return;
    event.preventDefault();
    const button=form.querySelector('button[type=submit]');button.disabled=true;progress.hidden=false;progress.value=0;message.textContent='Transfert du fichier en cours…';
    const request=new XMLHttpRequest();request.open('POST',form.action);request.responseType='document';
    request.upload.addEventListener('progress',e=>{if(e.lengthComputable){progress.value=Math.round(e.loaded/e.total*100);if(progress.value===100)message.textContent='Fichier envoyé — enregistrement sur le serveur…';}});
    request.addEventListener('load',()=>{
      const path=new URL(request.responseURL||form.action,location.href).pathname;
      if(request.status===200&&/^\/admin\/replays\/\d+\/preview$/.test(path)){
        message.textContent='Votre vidéo a été publiée avec succès.';
        setTimeout(()=>location.assign(request.responseURL),500);return;
      }
      const fieldError=request.response?.querySelector('.field-error')?.textContent?.trim();
      const requestId=request.getResponseHeader('X-Request-ID');
      message.textContent=fieldError||(request.status===413?'Fichier trop volumineux pour la configuration PHP du serveur.':request.status===403?'Session expirée ou envoi refusé. Rechargez la page.':'Envoi non confirmé par le serveur. Vérifiez les champs puis réessayez.')+(request.status>=500&&requestId?' Référence : '+requestId:'');
      button.disabled=false;
    });
    request.addEventListener('error',()=>{message.textContent='Connexion interrompue. Vérifiez la liste des vidéos avant de renvoyer le fichier.';button.disabled=false;});
    request.addEventListener('timeout',()=>{message.textContent='Le serveur ne confirme pas l’enregistrement. Vérifiez la liste des vidéos avant de réessayer.';button.disabled=false;});
    request.timeout=180000;
    request.send(new FormData(form));
  });
})();
</script>
<?php require dirname(__DIR__,2).'/layouts/footer.php'; ?>
