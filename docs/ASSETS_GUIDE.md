# Guide des assets

## Sources détectées

| Source intacte | Format | Dimensions/durée | Taille |
|---|---|---:|---:|
| `src/images/logo1.png` | PNG RGBA | 1024×1024 | 622 303 octets |
| `src/images/animation.mp4` | MP4 H.264 | 1280×720, 24 fps, 10,006 s | 3 114 802 octets |

La vidéo est déjà adaptée : 720p, débit vidéo ~2,16 Mb/s et audio ~129 kb/s. Aucune recompression n’a été faite. Les originaux ne sont jamais supprimés.

## Emplacements Flutter

- Logo : `assets/branding/logo/chbp_logo.png`
- Icône : `assets/branding/icon/chbp_icon.png`
- Aperçu : `assets/videos/previews/chbp_preview.mp4`

Les chemins sont centralisés dans `AppAssets`. `BrandingMediaConfig` choisit le média local ; l’URL distante est un exemple non opérationnel. La bannière met la vidéo en boucle, volume zéro, la met en pause hors onglet et libère son contrôleur. Le fallback utilise le gradient et le logo.

Pour remplacer une marque blanche, déposer les nouveaux fichiers, modifier `TenantBrandingConfig`, puis régénérer `flutter_launcher_icons` et `flutter_native_splash`.
