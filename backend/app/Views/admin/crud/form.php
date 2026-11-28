<?php
use Chbp\Security\Csrf;
$title=($creating?'Créer ':'Modifier ').$module;
require dirname(__DIR__,2).'/layouts/header.php';
$fields=['channels'=>['slug','name','short_name','description','country_code','language','category_id','logo_url','default_language','timezone','local_hls_url','production_hls_url','stream_url','stream_type','source_type','source_name','source_url','external_id','rights_status','stream_status','availability_status','is_visible','is_featured','web_player_url','display_order','status'],'programs'=>['channel_id','category_id','presenter','start_at','end_at','timezone','replay_id','status'],'replays'=>['slug','channel_id','program_id','category_id','video_type','video_url','duration_seconds','published_at','available_from','available_until','presenter','original_language','status'],'news'=>['slug','category_id','published_at','status'],'categories'=>['slug','icon','color','display_order','status'],'users'=>['full_name','email','role','status','preferred_language']][$module]??[];
?>
<p class="crumb">Administration / <?=htmlspecialchars($module)?> / <?=$creating?'Création':'Modification'?></p><h1><?=$creating?'Créer':'Modifier'?> — <?=htmlspecialchars($module)?></h1>
<?php if($errors):?><div class="alert">Certaines informations sont invalides. Vérifiez les champs indiqués.</div><?php endif;?>
<form class="admin-form" method="post" action="<?=$creating?'/admin/'.$module:'/admin/'.$module.'/'.(int)$item['id']?>"><?=Csrf::field()?>
<?php foreach($fields as $field):?><label><?=htmlspecialchars(str_replace('_',' ',ucfirst($field)))?>
<?php if(in_array($field,['is_visible','is_featured'],true)):?><input type="checkbox" name="<?=$field?>" value="1" <?=($item[$field]??($field==='is_visible'?1:0))?'checked':''?>>
<?php elseif($field==='source_type'):?><select name="source_type" required><?php foreach(['owned'=>'CHBP','partner'=>'Partenaire','external_public'=>'Externe publique'] as $value=>$label):?><option value="<?=$value?>" <?=($item[$field]??'owned')===$value?'selected':''?>><?=$label?></option><?php endforeach;?></select>
<?php elseif($field==='rights_status'):?><select name="rights_status" required><?php foreach(['owned'=>'Propriété CHBP','authorized'=>'Autorisé','verified_public'=>'Public vérifié','pending_review'=>'En attente','blocked'=>'Bloqué'] as $value=>$label):?><option value="<?=$value?>" <?=($item[$field]??'owned')===$value?'selected':''?>><?=$label?></option><?php endforeach;?></select>
<?php elseif($field==='availability_status'):?><select name="availability_status"><?php foreach(['unknown'=>'Inconnu','online'=>'En ligne','offline'=>'Hors ligne'] as $value=>$label):?><option value="<?=$value?>" <?=($item[$field]??'unknown')===$value?'selected':''?>><?=$label?></option><?php endforeach;?></select>
<?php elseif($field==='stream_status'):?><select name="stream_status" required><?php foreach(['unknown'=>'Inconnu','live'=>'En direct','offline'=>'Hors ligne','misconfigured'=>'Mal configuré'] as $value=>$label):?><option value="<?=$value?>" <?=($item[$field]??'unknown')===$value?'selected':''?>><?=$label?></option><?php endforeach;?></select><small>État piloté manuellement : les heartbeats et les tests techniques ne le modifieront pas.</small>
<?php elseif($field==='description'):?><textarea name="description" rows="4"><?=htmlspecialchars((string)($item[$field]??''),ENT_QUOTES,'UTF-8')?></textarea>
<?php else:?><input name="<?=$field?>" value="<?=htmlspecialchars((string)($item[$field]??''),ENT_QUOTES,'UTF-8')?>"><?php endif;?>
<?php if(isset($errors[$field])):?><small class="field-error"><?=htmlspecialchars($errors[$field])?></small><?php endif;?></label><?php endforeach;?>
<?php if($module==='channels'):?><small>Le lien public est généré depuis le slug, puis reste modifiable manuellement.</small><?php endif;?>
<?php if($module==='users'&&$creating):?><label>Mot de passe temporaire<input type="password" name="password" minlength="8" required></label><?php endif;?><div class="actions"><button>Enregistrer</button><a href="/admin/<?=$module?>">Annuler</a></div></form>
<?php require dirname(__DIR__,2).'/layouts/footer.php';?>
