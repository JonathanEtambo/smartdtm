# MediaMTX

OBS publie typiquement en RTMP/RTSP vers MediaMTX. Le mobile privilégie HLS : `http://SERVEUR:8888/NOM_DU_FLUX/index.m3u8`. Sources internes : `rtsp://SERVEUR:8554/NOM_DU_FLUX`. WebRTC éventuel : `http://SERVEUR:8889/NOM_DU_FLUX`.

Sur émulateur Android : `http://10.0.2.2:8888/live/TV/index.m3u8`. Sur le téléphone physique actuel : `http://192.168.0.128:8888/live/TV/index.m3u8`. La page `http://192.168.0.128:8888/live/TV/` est le lecteur Web MediaMTX et ne doit jamais être fournie à `video_player`.

MediaMTX et OBS doivent rester actifs, le téléphone et le PC doivent partager le même Wi-Fi, l’isolation des clients doit être désactivée et le port TCP 8888 doit être autorisé manuellement dans le pare-feu Windows. L’IP peut changer ; réserver `192.168.0.128` dans le routeur est recommandé. En production, exposer HLS derrière HTTPS. `MediaMtxConfig` centralise les URI et aucune URL ne doit entrer directement dans un widget.
