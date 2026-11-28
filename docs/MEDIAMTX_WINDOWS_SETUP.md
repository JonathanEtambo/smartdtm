# MediaMTX sous Windows

1. Télécharger la version Windows officielle de MediaMTX et placer `mediamtx.exe` dans `streaming/`.
2. Utiliser `streaming/mediamtx.yml`. L'API et les métriques ne sont pas exposées ; HLS écoute uniquement sur `127.0.0.1:8888`.
3. Lancer `streaming/start_chbp_streaming.bat`.
4. Publier vers `rtmp://127.0.0.1`, clé `chbp-tv`.
5. Vérifier le manifeste : `curl.exe http://127.0.0.1:8888/chbp-tv/index.m3u8` et rechercher `#EXTM3U`.

Les journaux sont écrits dans `streaming/logs/`. Ne pas exposer l'API d'administration MediaMTX via le tunnel.
