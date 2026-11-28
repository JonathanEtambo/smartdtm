# Lecteur vidéo plein écran

`CommonVideoPlayer` reste l’unique propriétaire du `VideoPlayerController`. Le bouton plein écran ouvre `FullscreenVideoPage` avec exactement la même instance. La route ne crée et ne libère aucun contrôleur : aucune seconde connexion HLS n’est ouverte.

À l’entrée, l’orientation passe en paysage et l’interface système en `immersiveSticky`. À la sortie, au retour Android et au `dispose`, le portrait et `edgeToEdge` sont restaurés. Le premier retour ferme le plein écran ; le suivant quitte l’écran Direct.

Les contrôles lecture/pause, volume et réduction disparaissent après trois secondes et reviennent au toucher. Le direct conserve son badge rouge et n’affiche pas de barre VOD. Les rediffusions conservent leur progression. Les tooltips sont traduits dans les trois langues.
