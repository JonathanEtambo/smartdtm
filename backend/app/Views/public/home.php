<?php
declare(strict_types=1);

$h = static fn(mixed $value): string => htmlspecialchars((string)$value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
$church = trim((string)($home['church']['name'] ?? '')) ?: 'Église DTM';
$contact = is_array($home['contact'] ?? null) ? $home['contact'] : [];
$description = trim((string)($contact['description'] ?? ''));
$address = trim((string)($contact['address'] ?? ''));
$email = filter_var($contact['email'] ?? '', FILTER_VALIDATE_EMAIL) ?: '';
$phone = trim((string)($contact['phone'] ?? ''));
$phoneHref = 'tel:' . preg_replace('/[^0-9+]/', '', $phone);
$hours = trim((string)($contact['hours'] ?? ''));
$website = trim((string)($contact['website'] ?? ''));

$safeImage = static function (mixed $value): ?string {
    $url = trim((string)$value);
    if ($url === '' || str_contains(rawurldecode($url), '..')) return null;
    if (str_starts_with($url, '/') && !str_starts_with($url, '//')) return $url;
    $parts = parse_url($url);
    $host = strtolower((string)(parse_url(getenv('SMARTDTM_VOD_SITE_URL') ?: 'https://live.fermekilo6.com', PHP_URL_HOST) ?: ''));
    return is_array($parts) && ($parts['scheme'] ?? '') === 'https'
        && strtolower((string)($parts['host'] ?? '')) === $host
        && !isset($parts['user']) && !isset($parts['pass']) ? $url : null;
};
$safeAction = static function (mixed $value): ?string {
    $url = trim((string)$value);
    if (str_starts_with($url, '/') && !str_starts_with($url, '//') && !str_contains(rawurldecode($url), '..')) return $url;
    $parts = parse_url($url);
    return is_array($parts) && ($parts['scheme'] ?? '') === 'https' && !empty($parts['host']) ? $url : null;
};
$churchLogo = CHBP_BRAND_LOGO;
$brandLogo = CHBP_BRAND_LOGO;
$siteUrl = rtrim((string)(getenv('SMARTDTM_VOD_SITE_URL') ?: 'https://live.fermekilo6.com'), '/');

$announcements = array_values(array_filter(is_array($home['announcements'] ?? null) ? $home['announcements'] : [],
    static fn(mixed $item): bool => is_array($item) && trim((string)($item['title'] ?? '')) !== ''));
$thoughts = is_array($home['thoughts'] ?? null) ? $home['thoughts'] : [];
$programs = is_array($home['programs'] ?? null) ? $home['programs'] : [];
$lives = array_values(array_filter(is_array($home['live'] ?? null) ? $home['live'] : [],
    static fn(mixed $item): bool => is_array($item) && ($item['broadcast_type'] ?? '') === 'live' && empty($item['stale'])));
$upcomingLives = array_values(array_filter(is_array($home['upcoming_live'] ?? null) ? $home['upcoming_live'] : [],
    static fn(mixed $item): bool => is_array($item) && ($item['broadcast_type'] ?? '') === 'upcoming' && empty($item['stale'])));
$confirmedYouTubeIds = array_merge(array_column($lives, 'youtube_video_id'), array_column($upcomingLives, 'youtube_video_id'));
$programs = array_values(array_filter($programs, static fn(mixed $item): bool => is_array($item)
    && (empty($item['youtube_video_id']) || !in_array($item['youtube_video_id'], $confirmedYouTubeIds, true))));
$replays = array_values(array_filter(is_array($home['replays'] ?? null) ? $home['replays'] : [],
    static fn(mixed $item): bool => is_array($item) && (int)($item['id'] ?? 0) > 0));
$playlists = array_values(array_filter(is_array($home['playlists'] ?? null) ? $home['playlists'] : [],
    static fn(mixed $item): bool => is_array($item) && (int)($item['id'] ?? 0) > 0 && (int)($item['video_count'] ?? 0) > 0));
$androidRelease = $home['app_releases']['android'] ?? null;
$windowsRelease = $home['app_releases']['windows'] ?? null;

// These recurring hours were already published in the previous template. They are not future events.
$services = [
    ['day' => 'Lundi', 'title' => "Prière d’intercession", 'time' => '17h30 – 18h30', 'note' => 'Prière et intercession communautaire.', 'icon' => '✦'],
    ['day' => 'Samedi', 'title' => "Culte d’enseignement", 'time' => '16h30 – 18h30', 'note' => 'Enseignement de la Parole de Dieu.', 'icon' => '◈'],
    ['day' => 'Dernier vendredi du mois', 'title' => 'Veillée de prière', 'time' => '22h00 – à l’aube', 'note' => 'Prière et consécration.', 'icon' => '✳'],
];
$socialLinks = [
    ['name' => 'WhatsApp', 'icon' => 'whatsapp', 'url' => 'https://whatsapp.com/channel/0029Vb6yPB3DZ4LgSBgg7H1h'],
    ['name' => 'Facebook', 'icon' => 'facebook', 'url' => 'https://www.facebook.com/share/1DCV2ex8HD/'],
    ['name' => 'Instagram', 'icon' => 'instagram', 'url' => 'https://www.instagram.com/eglisedtm?knvt=MTlnNWdwcGRzbXE2bg=='],
    ['name' => 'YouTube', 'icon' => 'youtube', 'url' => 'https://youtube.com/@eglisedtm?si=zdBf4EF5Xg2b6QMX'],
    ['name' => 'TikTok', 'icon' => 'tiktok', 'url' => 'https://www.tiktok.com/@eglisedtm?_r=1&_t=ZS-9BqS64ofDjY'],
    ['name' => 'X', 'icon' => 'twitter-x', 'url' => 'https://x.com/eglisedtm'],
];
?><!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="theme-color" content="#071321">
    <meta name="description" content="Découvrez <?=$h($church)?> : cultes, programmes, annonces et vidéos de notre communauté.">
    <meta property="og:type" content="website">
    <meta property="og:title" content="<?=$h($church)?> · DTM — Divine Experience">
    <meta property="og:description" content="Cultes, programmes et vie de <?=$h($church)?>.">
    <?php if (filter_var($siteUrl, FILTER_VALIDATE_URL) && str_starts_with($siteUrl, 'https://')): ?><meta property="og:image" content="<?=$h($siteUrl . $brandLogo)?>"><?php endif; ?>
    <title><?=$h($church)?> · DTM — Divine Experience</title>
    <link rel="icon" type="image/png" href="<?=$h($brandLogo)?>">
    <link rel="stylesheet" href="/assets/bootstrap-5.3.9.min.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <link rel="stylesheet" href="/assets/smartdtm-home.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <link rel="stylesheet" href="/assets/smartdtm-landing.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <link rel="stylesheet" href="/assets/app-home-download.css?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>">
    <script src="/assets/smartdtm-landing.js?v=<?=rawurlencode(CHBP_ASSET_VERSION)?>" defer></script>
</head>
<body class="landing-page">
<a class="skip-link" href="#contenu">Aller au contenu</a>
<header class="site-header" id="site-header">
    <a class="identity" href="#accueil" aria-label="<?=$h($church)?>, retour à l’accueil">
        <img src="<?=$h($churchLogo)?>" alt="" width="48" height="48">
        <span><strong><?=$h($church)?></strong><small>DIVINE EXPERIENCE</small></span>
    </a>
    <button class="menu-toggle" type="button" aria-controls="site-navigation" aria-expanded="false" aria-label="Ouvrir le menu">
        <span></span><span></span><span></span>
    </button>
    <nav id="site-navigation" aria-label="Navigation principale">
        <a href="#accueil">Accueil</a><a href="#eglise">Notre église</a><a href="#horaires">Cultes</a>
        <a href="#programmes">Programmes</a>
        <?php if ($announcements): ?><a href="#annonces">Annonces</a><?php endif; ?>
        <?php if ($thoughts): ?><a href="#pensees">Pensées</a><?php endif; ?>
        <?php if ($lives || $upcomingLives): ?><a href="#directs">Direct</a><?php endif; ?>
        <?php if ($replays || $playlists): ?><a href="#videos">Médias</a><?php endif; ?>
        <a href="#contact">Contact</a><a href="/my-dtm">My DTM</a><a href="/telecharger">Télécharger l'application</a><a class="nav-smartdtm" href="#smartdtm">SmartDTM <span aria-hidden="true">↗</span></a>
    </nav>
</header>
<main id="contenu">
    <section id="accueil" class="landing-hero" aria-labelledby="hero-title">
        <div class="hero-glow" aria-hidden="true"></div>
        <div class="hero-inner">
            <div class="hero-copy" data-reveal>
                <p class="eyebrow hero-welcome">Bienvenue à l'église DTM</p>
                <h1 id="hero-title">Un lieu pour <em>prier,</em> <br>grandir et partager.</h1>
                <p class="hero-church"><?=$h($church)?></p>
                <p class="hero-lead"><?=$description !== '' ? $h($description) : 'Découvrez les cultes, les programmes et les moments partagés par notre communauté.'?></p>
                <div class="hero-actions"><a class="button button-gold" href="#eglise">Découvrir notre église <span aria-hidden="true">↗</span></a><a class="button button-ghost" href="#programmes">Nos programmes</a></div>
                <a class="hero-scroll" href="#eglise"><span aria-hidden="true">↓</span> Explorer la page</a>
            </div>
            <div class="hero-scene" data-tilt aria-hidden="true">
                <div class="scene-orbit scene-orbit-one"></div><div class="scene-orbit scene-orbit-two"></div>
                <div class="scene-plane scene-plane-back"></div>
                <div class="scene-card"><img src="<?=$h($churchLogo)?>" alt="" width="280" height="280"></div>
                <div class="scene-plane scene-plane-front"><span>DTM</span><small>DIVINE EXPERIENCE</small></div>
            </div>
        </div>
        <div class="hero-foot"><span><?=$h($church)?> · SMARTDTM</span><a href="#smartdtm">Votre église, partout avec vous <span aria-hidden="true">↗</span></a></div>
    </section>

    <?php if($thoughts):?><section id="pensees" class="section thoughts-section" aria-labelledby="thoughts-title"><div class="section-heading"><div><p class="eyebrow">Paroles à partager</p><h2 id="thoughts-title">Pensées du jour et de la semaine</h2></div></div><div class="thoughts-grid">
    <?php foreach($thoughts as $thought): $thoughtImage=(string)($thought['image_url']??'');$thoughtImage=preg_match('#^/uploads/thoughts/[1-9][0-9]*/[a-f0-9]{40}\.(png|jpg|webp)$#D',$thoughtImage)?$thoughtImage:null;$authorPhoto=$safeImage($thought['author_photo_url']??null);?><article class="thought-card" style="<?=$thoughtImage?'--thought-image:url(\''.$h($thoughtImage).'\')':''?>"><div class="thought-card-content"><span class="thought-kind"><?=$thought['content_type']==='thought_day'?'Pensée du jour':'Pensée de la semaine'?></span><?php if(trim((string)$thought['title'])!=='Pensée'):?><h3><?=$h($thought['title'])?></h3><?php endif;?><p class="thought-text"><?=$h($thought['description'])?></p><?php if($thought['scripture_reference']):?><p class="thought-scripture"><?=$h($thought['scripture_reference'])?></p><?php endif;?><footer class="thought-author"><?php if($authorPhoto):?><img src="<?=$h($authorPhoto)?>" width="44" height="44" alt=""><?php else:?><span class="thought-avatar" aria-hidden="true">DTM</span><?php endif;?><span><strong><?=$h($thought['author_name'])?></strong><small><?=date('d/m/Y',strtotime((string)$thought['starts_at']))?> — <?=date('d/m/Y',strtotime((string)$thought['ends_at']))?></small></span></footer></div></article><?php endforeach;?></div></section><?php endif; ?>

    <?php if (empty($home['configured'])): ?><div class="site-notice" role="status"><strong>Configuration de l'église requise.</strong> Le contexte SmartDTM doit être configuré sur le serveur.</div><?php endif; ?>
    <?php if (!empty($home['errors'])): ?><div class="site-notice" role="alert">Certains contenus sont momentanément indisponibles : <?=$h(implode(', ', $home['errors']))?>.</div><?php endif; ?>

    <section id="eglise" class="section story-section" aria-labelledby="story-title">
        <div class="story-art" data-reveal><div class="story-art-frame"><img src="<?=$h($churchLogo)?>" alt="Logo de <?=$h($church)?>" loading="lazy"></div><span class="story-art-caption">UNE COMMUNAUTÉ · <?=$h($church)?></span></div>
        <div class="story-copy" data-reveal><p class="eyebrow">Bienvenue chez nous</p><h2 id="story-title">Notre église,<br><em>notre communauté.</em></h2>
            <?php if ($description !== ''): ?><p class="section-lead"><?=$h($description)?></p><?php endif; ?>
            <p>Nous vous accueillons pour la prière, l’enseignement de la Parole de Dieu et la communion fraternelle.</p>
            <?php if ($address !== ''): ?><div class="location-note"><span aria-hidden="true">⌖</span><span><?=$h($address)?></span></div><?php endif; ?>
            <a class="text-link" href="#contact">Obtenir les coordonnées <span aria-hidden="true">↗</span></a>
        </div>
    </section>

    <section id="horaires" class="section schedule-section" aria-labelledby="schedule-title">
        <div class="section-heading" data-reveal><div><p class="eyebrow">Se retrouver</p><h2 id="schedule-title">Nos rendez-vous <em>habituels.</em></h2></div><p>Des moments de prière et d’enseignement au fil de la semaine.</p></div>
        <div class="schedule-grid">
            <?php foreach ($services as $index => $service): ?><article class="schedule-card" data-reveal><span class="schedule-number">0<?=$index + 1?></span><span class="schedule-icon" aria-hidden="true"><?=$h($service['icon'])?></span><p class="schedule-day"><?=$h($service['day'])?></p><h3><?=$h($service['title'])?></h3><p class="schedule-time"><?=$h($service['time'])?></p><p class="schedule-note"><?=$h($service['note'])?></p></article><?php endforeach; ?>
        </div>
    </section>

    <section id="programmes" class="section programs-section" aria-labelledby="programs-title">
        <div class="section-heading" data-reveal><div><p class="eyebrow">À venir</p><h2 id="programs-title">Nos prochains <em>rendez-vous.</em></h2></div></div>
        <?php if ($programs): ?><div class="program-grid">
            <?php foreach ($programs as $program): ?><?php $programImage = $safeImage($program['thumbnail'] ?? $program['image_url'] ?? null); ?><article class="program-card" data-reveal>
                <?php if ($programImage): ?><div class="program-cover"><img src="<?=$h($programImage)?>" alt="" loading="lazy"></div><?php endif; ?>
                <div class="program-content"><p class="program-kicker">PROGRAMME · <?=$h($program['timezone'] ?? 'Africa/Kinshasa')?></p><h3><?=$h($program['title'] ?? '')?></h3>
                    <?php if (!empty($program['start_at'])): ?><p class="program-date"><time datetime="<?=$h(str_replace(' ', 'T', (string)$program['start_at']))?>"><?=$h($program['start_at'])?></time></p><?php endif; ?>
                    <?php if (!empty($program['description'])): ?><p><?=$h($program['description'])?></p><?php endif; ?>
                    <a class="text-link" href="/programs/<?=(int)($program['id'] ?? 0)?>">Voir le programme <span aria-hidden="true">↗</span></a></div>
            </article><?php endforeach; ?></div>
        <?php else: ?><div class="program-empty" data-reveal><span aria-hidden="true">✦</span><div><h3>Retrouvons-nous lors de nos cultes habituels.</h3><p>Les prochains programmes publiés apparaîtront ici. Consultez aussi les annonces de l’église.</p></div><a class="text-link" href="#horaires">Voir les horaires <span aria-hidden="true">↗</span></a></div><?php endif; ?>
    </section>

    <?php if ($lives || $upcomingLives): ?><section id="directs" class="section live-section" aria-labelledby="live-title"><div class="section-heading" data-reveal><div><p class="eyebrow">Diffusions officielles</p><h2 id="live-title">En direct et <em>à venir.</em></h2></div></div><div class="live-grid">
        <?php foreach ($lives as $live): ?><?php $videoId = (string)($live['youtube_video_id'] ?? ''); if (!preg_match('/^[A-Za-z0-9_-]{11}$/D', $videoId)) continue; ?><article class="live-card" data-reveal><span class="live-badge">● EN DIRECT</span><h3><?=$h($live['title'] ?? 'Direct')?></h3><?php if (!empty($live['is_embeddable'])): ?><div class="youtube-frame"><iframe loading="lazy" src="https://www.youtube.com/embed/<?=$h($videoId)?>" title="<?=$h($live['title'] ?? 'Direct YouTube')?>" allow="encrypted-media; picture-in-picture; web-share" allowfullscreen></iframe></div><?php endif; ?><a class="text-link" href="https://www.youtube.com/watch?v=<?=$h($videoId)?>">Regarder sur YouTube ↗</a></article><?php endforeach; ?>
        <?php foreach ($upcomingLives as $live): ?><article class="live-card live-upcoming" data-reveal><span class="live-badge">PROGRAMMÉ</span><h3><?=$h($live['title'] ?? 'Diffusion à venir')?></h3><p><?=$h($live['scheduled_start_at'] ?? 'Horaire à confirmer')?></p></article><?php endforeach; ?>
    </div></section><?php endif; ?>

    <?php if ($announcements): ?><section id="annonces" class="section announcements-section" aria-labelledby="announcements-title"><div class="section-heading" data-reveal><div><p class="eyebrow">La vie de l’église</p><h2 id="announcements-title">À la <em>une.</em></h2></div><p>Les informations publiées par notre église.</p></div>
        <div class="announcement-carousel" data-carousel tabindex="0" aria-label="Annonces de l’église"><div class="announcement-stage">
            <?php foreach ($announcements as $index => $item): ?><?php $cover = $safeImage($item['image_url'] ?? null); $action = $safeAction($item['action_url'] ?? null); ?><article class="announcement-slide" data-slide="<?=$index?>" aria-hidden="<?=$index === 0 ? 'false' : 'true'?>">
                <?php if ($cover): ?><img src="<?=$h($cover)?>" alt="" loading="lazy"><?php endif; ?><div class="announcement-shade"></div>
                <div class="announcement-copy"><p class="eyebrow"><?=$h($item['category'] ?? 'Annonce')?></p><h3><?=$h($item['title'])?></h3><?php if (!empty($item['description'])): ?><p><?=$h($item['description'])?></p><?php endif; ?><?php if ($action): ?><a href="<?=$h($action)?>">En savoir plus <span aria-hidden="true">↗</span></a><?php endif; ?></div>
            </article><?php endforeach; ?>
        </div><div class="carousel-controls"><button type="button" data-prev aria-label="Annonce précédente">←</button><div class="carousel-progress" aria-hidden="true"><span data-progress></span></div><span class="carousel-count" aria-live="polite"><span data-current>01</span> / <?=str_pad((string)count($announcements), 2, '0', STR_PAD_LEFT)?></span><button type="button" data-next aria-label="Annonce suivante">→</button></div></div>
    </section><?php endif; ?>

    <?php if ($replays || $playlists): ?><section id="videos" class="section media-section" aria-labelledby="media-title"><div class="section-heading" data-reveal><div><p class="eyebrow">SmartDTM · médias</p><h2 id="media-title">Revivez nos <em>moments forts.</em></h2></div><p>Vidéos originales publiées par l’église et playlists disponibles.</p></div>
        <?php if ($replays): ?><div class="media-grid"><?php foreach ($replays as $video): ?><?php $cover = $safeImage($video['thumbnail_url'] ?? $video['thumbnail'] ?? null); $videoLink = $safeAction($video['share_url'] ?? null) ?? '/videos/' . (int)$video['id']; ?><article class="media-card" data-reveal><a class="media-cover" href="<?=$h($videoLink)?>" aria-label="Ouvrir <?=$h($video['title'] ?? 'la vidéo')?> dans SmartDTM"><?php if ($cover): ?><img src="<?=$h($cover)?>" alt="" loading="lazy"><?php endif; ?><span class="media-play" aria-hidden="true">▶</span></a><div class="media-content"><p class="media-meta"><?=!empty($video['published_at']) ? $h(substr((string)$video['published_at'], 0, 10)) : 'Vidéo publiée'?></p><p class="media-meta"><?=(int)($video['view_count']??0)?> vues sur SmartDTM</p><h3><?=$h($video['title'] ?? 'Vidéo')?></h3><a class="text-link" href="<?=$h($videoLink)?>">Voir la vidéo <span aria-hidden="true">↗</span></a></div></article><?php endforeach; ?></div><?php endif; ?>
        <?php if ($playlists): ?><div class="playlist-block"><h3>Playlists à découvrir</h3><div class="playlist-grid"><?php foreach ($playlists as $playlist): ?><?php $cover = $safeImage($playlist['thumbnail'] ?? null); ?><a class="playlist-card" href="/playlists/<?=(int)$playlist['id']?>"><span class="playlist-cover"><?php if ($cover): ?><img src="<?=$h($cover)?>" alt="" loading="lazy"><?php else: ?><img src="<?=$h($brandLogo)?>" alt="" loading="lazy"><?php endif; ?></span><span class="playlist-copy"><strong><?=$h($playlist['title'] ?? 'Playlist')?></strong><small><?=(int)$playlist['video_count']?> vidéo(s) disponible(s)</small></span><span aria-hidden="true">↗</span></a><?php endforeach; ?></div></div><?php endif; ?>
    </section><?php endif; ?>

    <section id="smartdtm" class="section app-section" aria-labelledby="app-title"><div class="app-copy" data-reveal><p class="eyebrow">L’application SmartDTM</p><h2 id="app-title">Votre église,<br><em>partout avec vous.</em></h2><p>Retrouvez les directs, rediffusions, playlists, la Bible, vos notes et votre espace My DTM dans l’application SmartDTM.</p><div class="feature-list"><span>Directs</span><span>Rediffusions</span><span>Playlists</span><span>Téléchargements</span><span>Bible &amp; notes</span><span>My DTM</span></div><div class="app-download-actions" aria-label="Télécharger l'application"><?php foreach(['android'=>['label'=>'Android','item'=>$androidRelease],'windows'=>['label'=>'Windows','item'=>$windowsRelease]] as $platform=>$release):?><div class="app-download-option"><strong><?=$h($release['label'])?></strong><?php if($release['item']):?><small>Version <?=$h($release['item']['version_name'])?></small><a href="/download/<?=$platform?>/latest" download>Télécharger <?=$h($release['label'])?> ↗</a><?php else:?><small>Version bientôt disponible</small><?php endif;?></div><?php endforeach;?></div><div class="app-download-links"><a href="/telecharger">Voir toutes les versions ↗</a><a href="#videos">Découvrir SmartDTM ↗</a></div></div><div class="app-visual" data-reveal aria-hidden="true"><div class="app-window"><div class="app-window-bar"><i></i><i></i><i></i><span>SmartDTM</span></div><div class="app-window-content"><img src="<?=$h($brandLogo)?>" alt=""><strong>SmartDTM</strong><span><?=$h($church)?></span></div></div><div class="app-phone"><div class="app-phone-top"></div><img src="<?=$h($brandLogo)?>" alt=""><strong>SmartDTM</strong><small>Votre église, partout avec vous.</small></div></div></section>

    <section id="contact" class="section contact-section" aria-labelledby="contact-title"><div data-reveal><p class="eyebrow">Restons proches</p><h2 id="contact-title">Une question ?<br><em>Parlons ensemble.</em></h2><p>Les coordonnées publiées par l’église sont disponibles ci-dessous.</p></div><div class="contact-panel" data-reveal><h3><?=$h($church)?></h3>
        <?php if ($address !== ''): ?><div class="contact-line"><span>Adresse</span><strong><?=$h($address)?></strong></div><?php endif; ?>
        <?php if ($phone !== ''): ?><div class="contact-line"><span>Téléphone</span><a href="<?=$h($phoneHref)?>"><?=$h($phone)?></a></div><?php endif; ?>
        <?php if ($email !== ''): ?><div class="contact-line"><span>E-mail</span><a href="mailto:<?=$h($email)?>"><?=$h($email)?></a></div><?php endif; ?>
        <?php if ($hours !== ''): ?><div class="contact-line"><span>Accueil</span><strong><?=$h($hours)?></strong></div><?php endif; ?>
        <?php if ($website !== '' && ($url = $safeAction($website))): ?><a class="text-link" href="<?=$h($url)?>">Site officiel <span aria-hidden="true">↗</span></a><?php endif; ?>
        <div class="social-block"><h4>Suivez l’Église DTM</h4><div class="social-links">
            <?php foreach ($socialLinks as $social): ?><a href="<?=$h($social['url'])?>" target="_blank" rel="noopener noreferrer"><img class="social-icon" src="/assets/bootstrap-social/<?=$h($social['icon'])?>.svg" width="18" height="18" alt=""><span><?=$h($social['name'])?></span><span aria-hidden="true">↗</span></a><?php endforeach; ?>
        </div></div>
        <?php if ($address === '' && $phone === '' && $email === '' && $website === ''): ?><p>Les coordonnées seront publiées prochainement.</p><?php endif; ?>
    </div></section>
</main>
<footer class="site-footer"><div><a class="footer-brand" href="#accueil"><img src="<?=$h($churchLogo)?>" alt="" width="48" height="48"><strong><?=$h($church)?></strong></a><p>DTM — Divine Experience · Propulsé par SmartDTM</p><div class="footer-social" aria-label="Réseaux sociaux de l’Église DTM"><?php foreach ($socialLinks as $social): ?><a href="<?=$h($social['url'])?>" target="_blank" rel="noopener noreferrer" aria-label="<?=$h($social['name'])?>"><img class="social-icon" src="/assets/bootstrap-social/<?=$h($social['icon'])?>.svg" width="18" height="18" alt=""></a><?php endforeach; ?></div></div><nav aria-label="Navigation de pied de page"><a href="#eglise">Notre église</a><a href="#horaires">Cultes</a><a href="#programmes">Programmes</a><a href="/telecharger">Télécharger l'application</a><a href="#contact">Contact</a></nav><div class="footer-bottom"><span>© <?=date('Y')?> <?=$h($church)?></span><a href="/admin/login">Administration</a></div></footer>
</body>
</html>
