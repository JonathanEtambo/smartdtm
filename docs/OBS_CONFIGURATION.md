# Configuration OBS et FFmpeg

Dans OBS : service personnalisé, serveur `rtmp://127.0.0.1`, clé `chbp-tv`. Réglages de test : 854×480, 25 FPS, H.264, CBR 800 Kbit/s, AAC 64 Kbit/s, images clés toutes les 2 secondes.

Pour une vidéo en boucle :

```powershell
streaming\publish_test_video.bat C:\chemin\video_test.mp4
```

Le script applique `libx264`, preset `veryfast`, 800 Kbit/s, GOP 50 et AAC 44,1 kHz. Arrêter OBS doit conduire le lecteur à afficher « hors ligne » sans crash.
