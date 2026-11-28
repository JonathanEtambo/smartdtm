# Intégration Flutter streaming

La liste n'est pas codée en dur. `ChannelRepository` appelle `GET /api/v1/channels` et conserve la dernière réponse valide dans SharedPreferences. L'écran permet le rafraîchissement manuel, affiche les états vide/erreur/hors ligne et utilise le lecteur `video_player` déjà présent.

Configurer l'API au build :

```powershell
flutter run --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://10.0.2.2:8088/api/v1
```

En production, employer une URL HTTPS. Le contrôleur vidéo est géré par `CommonVideoPlayer`, incluant nouvelle tentative, rotation/plein écran et libération dans `dispose`.
