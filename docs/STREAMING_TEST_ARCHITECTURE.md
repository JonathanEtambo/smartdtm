# Architecture de test streaming CHBP

Chaîne vidéo : OBS/FFmpeg → RTMP `rtmp://127.0.0.1/chbp-tv` → MediaMTX → HLS local `http://127.0.0.1:8888/chbp-tv/index.m3u8` → Cloudflare Named Tunnel → `https://live.fermekilo6.com/chbp-tv/index.m3u8`.

Le backend PHP transporte uniquement les métadonnées. Flutter appelle `/api/v1/channels`, puis lit directement le HLS. Le heartbeat local informe le backend toutes les 30 secondes ; après 120 secondes sans signal, le cron marque le flux hors ligne.

Cette architecture est réservée au développement et à la démonstration. Cloudflare Tunnel n'est pas un CDN vidéo. La capacité dépend du débit montant local ; viser initialement 5 à 10 spectateurs et mesurer avant toute annonce. Une diffusion massive exige une plateforme vidéo, un VPS adapté ou un CDN.
