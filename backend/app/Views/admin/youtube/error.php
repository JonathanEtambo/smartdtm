<?php declare(strict_types=1); ?>
<!doctype html><html lang="fr"><head><meta charset="utf-8"><title>YouTube — opération impossible</title></head><body>
<h1>Opération YouTube impossible</h1>
<p><?= htmlspecialchars($code, ENT_QUOTES, 'UTF-8') ?></p>
<?php if ($code === 'YOUTUBE_SCHEMA_MISSING'): ?><p>Les tables YouTube sont absentes. Vérifiez l'application de la migration 012 sur la base utilisée par ce site.</p><?php endif; ?>
<?php if ($code === 'YOUTUBE_CONFIG_MISSING'): ?><p>La configuration YouTube du backend n'a pas été déployée. Vérifiez le fichier config/config.php du site.</p><?php endif; ?>
<?php if (!empty($adminDiagnostic)): ?>
<h2>Détails de l'erreur</h2>
<dl>
<?php foreach ($adminDiagnostic as $label => $value): ?>
<dt><?= htmlspecialchars((string)$label, ENT_QUOTES, 'UTF-8') ?></dt>
<dd><code><?= htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8') ?></code></dd>
<?php endforeach; ?>
</dl>
<?php endif; ?>
<?php if ($code === 'CHANNEL_FORMAT_REQUIRES_CONFIRMATION'): ?><p>Confirmez l'identifiant canonique UC… de la chaîne sur YouTube et saisissez-le dans le formulaire. Les URL ambiguës ne sont pas résolues par approximation.</p><?php endif; ?>
<a href="/admin/youtube">Retour à l'administration YouTube</a></body></html>
