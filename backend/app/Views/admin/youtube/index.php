<?php
declare(strict_types=1);
use Chbp\Security\Csrf;
$title = 'YouTube — LosamboConnect';
$escape = static fn($value): string => htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8');
require dirname(__DIR__,2).'/layouts/header.php';
?>
<h1>YouTube — diffusion des églises</h1>
<?php if ($message): ?><p role="status"><?= $escape($message) ?></p><?php endif; ?>
<p><?= $active ?> chaînes actives · <?= count($channels)-$active ?> inactives · <?= $lives ?> directs confirmés</p>
<p>API <?= $enabled ? 'activée' : 'désactivée' ?> · Synchronisation <?= $syncEnabled ? 'activée' : 'désactivée' ?>.</p>
<p>Quota estimé aujourd'hui (journée Pacific Time) : <?= (int)$quota['units'] ?> unités hors recherche ;
recherches : <?= (int)($quota['operations']['search'] ?? 0) ?> / <?= (int)$searchLimit ?> appels.
<?= !empty($quota['blocked']) ? 'Quota général bloqué.' : '' ?> <?= !empty($quota['search_blocked']) ? 'Quota de recherche bloqué.' : '' ?></p>
<form method="post"><?= Csrf::field() ?><input type="hidden" name="action" value="connectivity"><button>Tester la connexion (3 essais / 5 minutes)</button></form>
<h2>Enregistrer une chaîne</h2>
<p>Utiliser un identifiant UC…, une URL /channel/UC… ou /@nom/videos. Pour une ancienne URL ambiguë, confirmer son identifiant canonique depuis YouTube puis le saisir ici. Aucune chaîne n'est choisie automatiquement par recherche approximative.</p>
<form method="post">
<?= Csrf::field() ?><input type="hidden" name="action" value="register">
<label>Identifiant ou URL officielle <input name="channel_input" required maxlength="2048"></label>
<?php if ($scope === null): ?><label>Église <select name="church_id"><option value="">Non affectée (non publique)</option><?php foreach ($churches as $church): ?><option value="<?= (int)$church['id'] ?>"><?= $escape($church['name']) ?></option><?php endforeach; ?></select></label><?php endif; ?>
<button>Résoudre et enregistrer</button></form>
<?php foreach ($channels as $channel): ?>
<section><h2><?= $escape($channel['name']) ?></h2>
<p><?= $escape($channel['youtube_channel_id']) ?> · Dernière synchronisation UTC : <?= $escape($channel['last_synced_at'] ?? 'Jamais') ?></p>
<p>Dernier diagnostic : <?= $escape($channel['last_error'] ?? 'Aucun') ?></p>
<form method="post"><?= Csrf::field() ?><input type="hidden" name="action" value="configure"><input type="hidden" name="channel_id" value="<?= (int)$channel['id'] ?>">
<?php if ($scope === null): ?><label>Église <select name="church_id"><option value="">Non affectée</option><?php foreach ($churches as $church): ?><option value="<?= (int)$church['id'] ?>" <?= (int)$church['id']===(int)$channel['church_id'] ? 'selected' : '' ?>><?= $escape($church['name']) ?></option><?php endforeach; ?></select></label><?php endif; ?>
<label><input type="checkbox" name="is_active" <?= $channel['is_active'] ? 'checked' : '' ?>>Synchronisation et visibilité actives</label>
<label><input type="checkbox" name="is_primary" <?= $channel['is_primary'] ? 'checked' : '' ?>>Chaîne principale de l'église</label><button>Enregistrer</button></form>
<form method="post"><?= Csrf::field() ?><input type="hidden" name="channel_id" value="<?= (int)$channel['id'] ?>">
<label>Opération <select name="action"><option value="sync:videos">Découvrir les vidéos</option><option value="sync:live">Contrôler et découvrir les directs</option><option value="sync:status">Actualiser les statuts</option><option value="sync:channels">Actualiser la chaîne</option></select></label><button>Synchroniser cette chaîne</button></form>
<form method="post"><?= Csrf::field() ?><input type="hidden" name="action" value="manual-video"><input type="hidden" name="channel_id" value="<?= (int)$channel['id'] ?>"><label>Vidéo de secours <input name="video_input" required placeholder="https://www.youtube.com/watch?v=…" maxlength="2048"></label><button>Vérifier et ajouter</button></form>
<form method="post"><?= Csrf::field() ?><input type="hidden" name="action" value="manual-live"><input type="hidden" name="channel_id" value="<?= (int)$channel['id'] ?>"><label>URL officielle du direct <input name="video_input" required placeholder="https://www.youtube.com/live/…" maxlength="2048"></label><button>Vérifier un direct YouTube</button></form>
</section>
<?php endforeach; ?>
<h2>Dernières synchronisations</h2>
<table><thead><tr><th>Chaîne</th><th>Action</th><th>Début UTC</th><th>Fin UTC</th><th>Vidéos / nouveaux directs</th><th>Quota</th><th>Diagnostic</th></tr></thead><tbody>
<?php foreach ($logs as $log): ?><tr><td><?= (int)$log['channel_id'] ?></td><td><?= $escape($log['action']) ?></td><td><?= $escape($log['started_at']) ?></td><td><?= $escape($log['ended_at'] ?? 'Interrompue ou en cours') ?></td><td><?= (int)$log['videos_detected'] ?> / <?= (int)$log['new_lives_detected'] ?></td><td><?= (int)$log['quota_consumed_est'] ?></td><td><?= $escape($log['errors'] ?? 'OK') ?></td></tr><?php endforeach; ?>
</tbody></table>
<?php require dirname(__DIR__,2).'/layouts/footer.php'; ?>
