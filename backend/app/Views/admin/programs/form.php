<?php
$title=$editing?'Modifier le programme':'Publier un programme';require dirname(__DIR__,2).'/layouts/header.php';
$h=static fn(mixed $v):string=>htmlspecialchars((string)$v,ENT_QUOTES|ENT_SUBSTITUTE,'UTF-8');
$value=static fn(string $key):string=>$h($item[$key]??'');
?>
<p class="crumb">Administration / Programmes</p>
<div class="page-head"><div><h1><?=$h($title)?></h1><p class="muted">Un programme peut être publié sans diffusion vidéo.</p></div><a class="button secondary" href="/admin/programs">Tous les programmes</a></div>
<?php if($errors):?><div class="alert" role="alert">Vérifiez les champs indiqués.</div><?php endif;?>
<form class="admin-form" method="post" action="<?=$editing?'/admin/programs/'.(int)$item['id']:'/admin/programs'?>">
<?=\Chbp\Security\Csrf::field()?><h2>Le programme</h2>
<label>Titre <input name="title" required maxlength="255" value="<?=$value('title')?>"><?php if(isset($errors['title'])):?><small class="field-error"><?=$h($errors['title'])?></small><?php endif;?></label>
<label>Description <textarea name="description" rows="4"><?=$value('description')?></textarea></label>
<label>Type de programme <select name="category_id"><option value="">Autre programme</option><?php foreach($categories as $category):?><option value="<?=(int)$category['id']?>" <?=((int)($item['category_id']??0)===(int)$category['id'])?'selected':''?>><?=$h($category['slug'])?></option><?php endforeach;?></select><?php if(isset($errors['category_id'])):?><small class="field-error"><?=$h($errors['category_id'])?></small><?php endif;?></label>
<label>Lieu ou mode de participation <input name="venue" maxlength="255" value="<?=$value('venue')?>" placeholder="Ex. Temple principal ou en ligne"></label>
<h2>Date et heure</h2><p class="muted">Fuseau horaire : <?=$h($timezone)?></p>
<label>Début <input type="datetime-local" name="start_at" required value="<?=$h(str_replace(' ','T',substr((string)($item['start_at']??''),0,16)))?>"><?php if(isset($errors['start_at'])):?><small class="field-error"><?=$h($errors['start_at'])?></small><?php endif;?></label>
<label>Fin (facultative) <input type="datetime-local" name="end_at" value="<?=$h(str_replace(' ','T',substr((string)($item['end_at']??''),0,16)))?>"><small>À défaut, une durée de deux heures est utilisée.</small><?php if(isset($errors['end_at'])):?><small class="field-error"><?=$h($errors['end_at'])?></small><?php endif;?></label>
<details><summary>Diffusion en direct (facultative)</summary><label>URL YouTube officielle <input type="url" name="youtube_url" value="<?=$h(!empty($item['youtube_video_id'])?'https://www.youtube.com/watch?v='.$item['youtube_video_id']:($item['youtube_url']??''))?>" placeholder="https://www.youtube.com/watch?v=…"><small>Ce lien n'active pas le statut « EN DIRECT » ; seule une synchronisation confirmée le peut.</small><?php if(isset($errors['youtube_url'])):?><small class="field-error"><?=$h($errors['youtube_url'])?></small><?php endif;?></label></details>
<h2>Publication</h2><label>Statut <select name="status"><?php foreach(['draft'=>'Brouillon','scheduled'=>'Programmé','published'=>'Publié','cancelled'=>'Annulé','completed'=>'Terminé'] as $key=>$label):?><option value="<?=$key?>" <?=(($item['status']??'draft')===$key)?'selected':''?>><?=$label?></option><?php endforeach;?></select><?php if(isset($errors['status'])):?><small class="field-error"><?=$h($errors['status'])?></small><?php endif;?></label>
<div class="actions"><button type="submit">Enregistrer le programme</button><a href="/admin/programs">Annuler</a></div></form>
<?php require dirname(__DIR__,2).'/layouts/footer.php'; ?>
