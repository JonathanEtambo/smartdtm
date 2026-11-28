# Configuration du direct

Une chaîne stocke `local_hls_url`, `production_hls_url`, `web_player_url`, `stream_status` et `last_stream_check_at`. En production, utiliser une URL HTTPS Cloudflare Tunnel se terminant par `.m3u8`.

Le test manuel télécharge au maximum 4 Kio avec un timeout de 1 à 10 secondes et vérifie `#EXTM3U`. Son résultat est mis en cache dans la chaîne ; l’endpoint mobile `/channels/{id}/live` ne sonde donc pas MediaMTX à chaque appel.

Ne placez jamais de jeton Cloudflare dans ces champs ni dans une réponse API. Le lecteur Web `/live/TV/` n’est pas la playlist Flutter `/live/TV/index.m3u8`.
