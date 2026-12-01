<?php
declare(strict_types=1);
$h = static fn(mixed $value): string => htmlspecialchars((string)$value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
$title = (string)($video['title'] ?? 'Vidéo SmartDTM');
$source = (string)($video['video_url'] ?? '');
$description = trim((string)($video['short_description'] ?? ''));
$isSharePage = !empty($sharePage);
?>
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="theme-color" content="#071321">
    <meta name="description" content="Regardez <?=$h($title)?> sur SmartDTM.">
    <title><?=$h($title)?> · SmartDTM</title>
    <link rel="icon" type="image/png" href="<?=$h(CHBP_BRAND_LOGO)?>">
    <link rel="stylesheet" href="/assets/smartdtm-home.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <link rel="stylesheet" href="/assets/share_video.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <script defer src="/assets/share_video.js?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>"></script>
</head>
<body class="vod-page-body secure-video-page">
<a class="secure-skip" href="#secure-main">Aller au lecteur</a>
<header class="site-header vod-page-header">
    <a class="identity" href="/"><img src="<?=$h(CHBP_BRAND_LOGO)?>" alt="" width="46" height="46"><strong>SmartDTM</strong></a>
    <nav aria-label="Navigation principale"><a href="/">Accueil</a><a href="/#videos">Vidéos</a></nav>
</header>
<main id="secure-main" class="secure-layout">
    <div class="secure-intro">
        <p class="eyebrow">REDIFFUSION · ÉGLISE DTM</p>
        <h1><?=$h($title)?></h1>
        <p id="view-count"><?= (int)($video['view_count']??0) ?> vues sur SmartDTM</p>
        <?php if ($description !== ''): ?><p><?=$h($description)?></p><?php endif; ?>
    </div>
    <div class="secure-frame">
        <video id="video" data-replay-id="<?=(int)$video['id']?>" data-source="<?=$h($source)?>" controls controlslist="nodownload" playsinline preload="none" poster="<?=$h($video['thumbnail_url'] ?? '')?>" aria-label="Lecture de <?=$h($title)?>"></video>
        <button type="button" id="play-video" class="secure-play-overlay" disabled><span aria-hidden="true">▶</span> Lire la vidéo</button>
    </div>
    <p id="auth-error" class="secure-status" role="status" aria-live="polite">Préparation du lecteur…</p>
    <div class="video-actions secure-actions">
        <button type="button" id="replay-video" hidden>↺ Relire la vidéo</button>
        <?php if (!$isSharePage && !empty($video['download_allowed'])): ?><button type="button" id="download-video">Télécharger</button><?php endif; ?>
        <?php if (!empty($shareCode)): ?><a class="secure-app-link" href="smartdtm://v/<?=$h($shareCode)?>">Ouvrir dans l’application <span aria-hidden="true">↗</span></a><?php endif; ?>
        <a class="secure-back-link" href="/#videos">Découvrir d’autres vidéos</a>
    </div>
</main>
</body>
</html>
