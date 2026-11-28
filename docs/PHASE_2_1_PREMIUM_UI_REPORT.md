# Phase 2.1 — Premium UI

La phase centralise la palette, le gradient, les espacements, rayons, ombres, typographie et couleurs de marque. Elle ajoute `ChbpLogo`, `PremiumBroadcastHero`, une introduction Flutter courte, l’icône native officielle et le splash natif statique.

L’accueil affiche une seule vidéo locale active. `TickerMode` suspend l’aperçu lorsque l’utilisateur quitte l’onglet. Le direct utilise une surface bleu nuit et le branding officiel. Les thèmes clair, sombre et système, les trois langues, les favoris, la progression, les repositories et MediaMTX restent inchangés.

La recette automatisée couvre le logo, les assets, la marque blanche, le hero, son fallback, les thèmes, le russe sur 360×640, les cinq destinations et l’action direct. La recette manuelle recommandée couvre 360×640, 390×844, 430×932 et paysage sur un appareil réel, car les tests widgets ne décodent pas la vidéo native.

## Validation finale

- `flutter analyze` : aucune anomalie.
- `flutter test` : 31/31 réussis.
- `flutter build apk --debug` : réussi en 33,3 s.
- APK : 266 125 626 octets, contre 205 179 505 avant refonte, soit +60 946 121 octets (+29,7 %).

Le poids est principalement celui d’un APK debug universel : quatre `libflutter.so` totalisent environ 158 Mo, la couche Vulkan de validation 14,8 Mo et `kernel_blob.bin` 56,7 Mo. La vidéo officielle représente 3,1 Mo. Pour la distribution, utiliser un App Bundle release ou `--split-per-abi`, pas l’APK debug universel.

L’APK a été installé avec succès sur un TECNO KL5 Android 14. La capture `docs/screenshots/device-initial-valid.png` confirme le rendu russe, le hero vidéo, le logo, les CTA, le badge direct et la navigation.
