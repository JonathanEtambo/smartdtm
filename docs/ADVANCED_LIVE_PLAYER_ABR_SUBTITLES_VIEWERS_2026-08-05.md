# CHBP — Lecteur live avancé, ABR, sous-titres et spectateurs

## Verdict actuel

**LECTEUR LIVE AVANCÉ CHBP : PARTIAL**

La phase est arrêtée à l’étape 2 de l’ordre obligatoire : aucun manifeste HLS actif n’est actuellement disponible et aucun manifeste maître multiqualité n’a encore été produit. Il serait incorrect d’intégrer des choix 360p/480p/720p dans Flutter avant leur existence réelle.

## État stable sauvegardé

- Branche : `codex/stable-before-advanced-player`
- Commit : `a969f56` — `Stable live streaming before ABR subtitles and viewers`
- Tag : `chbp-live-stable-before-advanced-player`
- Médias téléversés et APK volontairement exclus du commit.

## Audit du 5 août 2026

### API et manifeste

- Chaîne API : `chbp-tv`
- URL annoncée : `https://learn-cited-color-turn.trycloudflare.com/live/TV/index.m3u8`
- Résultat public : HTTP 404
- Résultat local sur `127.0.0.1:8888` pour `TV`, `chbp-tv`, avec et sans préfixe `/live` : HTTP 404
- Type du manifeste : indisponible actuellement
- Nombre de variantes détectées : 0
- Pistes audio détectables : 0
- Pistes de sous-titres détectables : 0

### OBS et dernier direct réel

- OBS fonctionne, mais le direct a été arrêté manuellement à `10:33:19`.
- Source RTMP OBS : `rtmp://localhost/live` (clé non copiée dans ce rapport)
- Dernière résolution de sortie : `424×240`
- Résolution de base : `1280×720`
- Fréquence : 30 fps
- Encodeur vidéo : x264, preset `veryfast`
- Débit vidéo : environ 200 Kbit/s
- Audio : AAC, configuration actuelle 128 Kbit/s ; le dernier log de session indique 96 Kbit/s
- Images clés : à vérifier dans OBS avant la reprise
- Le dernier flux était une qualité unique, pas un HLS adaptatif.

### MediaMTX et tunnel

- MediaMTX 1.19.3 actif, environ 36 Mo de mémoire au moment de l’audit
- RTMP écoute sur le port 1935
- HLS écoute sur le port 8888
- Cloudflare Tunnel actif vers `http://localhost:8888`
- Configuration du dépôt : HLS avec segments de 2 secondes, 7 segments
- Aucun publisher actif au moment du test, d’où les réponses 404.

### Machine de diffusion

- CPU : Intel Core i5-8250U, 4 cœurs / 8 threads
- GPU : Intel UHD Graphics 620
- Accélération potentielle : Intel Quick Sync
- FFmpeg autonome : non détecté dans le PATH ni dans les emplacements usuels examinés
- Encodeur sélectionné actuellement par OBS : logiciel x264
- Charge, température et images perdues ABR : non mesurables avant installation de FFmpeg et lancement du transcodage

### Flutter

- Lecteur commun : package `video_player` 2.10.1
- Android utilise ExoPlayer via le plugin
- Lecture HLS simple, plein écran, cycle de vie, reprise réseau et MP4 existants à préserver
- L’API publique du plugin utilisé n’expose pas actuellement dans ce projet une sélection détaillée des variantes ni des pistes WebVTT externes.
- Aucun changement de bibliothèque ne sera fait avant validation du manifeste maître et un prototype isolé.

## Architecture ABR prévue

L’architecture cible reste : OBS vers une entrée MediaMTX, FFmpeg pour transcoder réellement 360p/480p/720p, puis publication d’un manifeste maître HLS. Sur cette machine, commencer par deux variantes (360p et 480p) est plus prudent ; 720p ne sera ajouté qu’après mesure CPU/GPU.

## Sous-titres

- Aucune piste réelle FR/EN/RU n’est actuellement disponible.
- La première implémentation prévue concerne les WebVTT préparés des rediffusions.
- Aucun sous-titrage ou traduction automatique en direct ne sera simulé.

## Compteur de spectateurs

- Non implémenté à ce stade, car il vient après la validation ABR selon l’ordre demandé.
- Architecture retenue : sessions anonymes, token temporaire stocké sous forme de hash, heartbeat de 30 secondes, TTL de 90 secondes.
- Le compteur représentera des sessions de lecture récemment actives, pas des utilisateurs uniques.

## Nouvelle vérification après reprise OBS

- Le manifeste local répond HTTP 200 avec `?cookieCheck=1` et contient `#EXTM3U`.
- Le manifeste public répond HTTP 200 avec `?cookieCheck=1` et contient `#EXTM3U`.
- La playlist vidéo enfant est accessible en local et en public.
- Un segment public référencé a répondu HTTP 200 avec le type `video/mp4`.
- Le manifeste MediaMTX contient actuellement une seule variante réelle : `424×240`, 30 fps, bande passante annoncée 214511 bit/s, codecs `avc1.640015,mp4a.40.2`.
- Il s’agit donc d’un manifeste maître MediaMTX à une seule variante, pas encore d’un ABR à trois qualités.
- La configuration réellement reçue ne correspond pas encore aux valeurs annoncées `854×480 / 25 fps`.
- `C:\ffmpeg\bin\ffmpeg.exe` et `C:\ffmpeg\bin\ffprobe.exe` sont absents sur la machine au moment du contrôle.

### Contrôle suivant après installation FFmpeg

- FFmpeg et FFprobe sont maintenant exécutables depuis `C:\ffmpeg\bin`.
- FFprobe mesure toujours la source réelle à `424×240`, `30/1 fps`, vidéo H.264 High et audio AAC-LC 48 kHz stéréo.
- Le profil OBS actif `Sans_nom` contient encore `OutputCX=424`, `OutputCY=240`, `FPSCommon=30` et `VBitrate=200`.
- Le journal de la diffusion relancée à `10:55:57` confirme un débit vidéo de 200 Kbit/s et un intervalle d’images clés de 250 images, et non 900 Kbit/s avec une image clé toutes les deux secondes.
- Conclusion : les réglages demandés n’ont pas été enregistrés dans le profil OBS actif ou ont été appliqués à un autre profil. Aucun transcodage ABR n’a été lancé.

## Prochaine condition de reprise

1. Extraire ou installer FFmpeg afin que `C:\ffmpeg\bin\ffmpeg.exe` et `ffprobe.exe` existent réellement.
2. Corriger ou confirmer la sortie OBS, actuellement reçue en `424×240 / 30 fps`.
3. Mesurer ensuite la source avec `ffprobe`.
5. Produire d’abord deux variantes et un vrai `master.m3u8`.
6. Tester ce manifeste dans VLC et par HTTP avant toute modification Flutter.

## Limitations confirmées

- La machine locale devra transcoder chaque variante supplémentaire.
- Cloudflare Tunnel n’est pas un CDN vidéo.
- Le 720p peut être trop coûteux avec x264 sur ce CPU ; Quick Sync devra être testé.
- Les qualités manuelles ne peuvent exister que si le manifeste contient réellement ces variantes.
- Les pistes FR/EN/RU devront être fournies comme vrais fichiers WebVTT.
- Un verdict PASS exige encore les tests multiqualités, trois langues, plusieurs appareils, analyse Flutter et APK.
