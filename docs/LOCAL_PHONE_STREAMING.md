# Streaming local sur téléphone

Flux Flutter HLS : `http://192.168.0.128:8888/live/TV/index.m3u8`  
Lecteur Web MediaMTX : `http://192.168.0.128:8888/live/TV/`  
Émulateur : `http://10.0.2.2:8888/live/TV/index.m3u8`

`/live/TV/` est une page HTML ; `/live/TV/index.m3u8` est la playlist HLS. `localhost` sur Android désigne le téléphone et non le PC. Utiliser l’IP LAN du serveur, qui peut changer si elle n’est pas réservée dans le routeur.

Avant le test : lancer MediaMTX, publier `live/TV` depuis OBS, placer les deux appareils sur le même Wi-Fi, désactiver l’isolation des clients et autoriser TCP 8888 dans le pare-feu Windows. L’application autorise le HTTP uniquement pour `192.168.0.128` et `10.0.2.2`; la production reste HTTPS.

Commande : `flutter run -d 126801551L004306 --dart-define=APP_ENV=local`. Le lecteur effectue au maximum trois reconnexions après 2, 4 et 6 secondes. Le Wi-Fi détecté ne prouve pas que MediaMTX est joignable.
