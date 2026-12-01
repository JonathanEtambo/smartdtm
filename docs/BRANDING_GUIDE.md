# Identité visuelle SmartDTM

Le sceau officiel de l’Assemblée Chrétienne La Dernière Trompette est conservé dans `assets/branding/source/dtm_official.jpg`. Le fond bleu du fichier est `#02103D`. Afficher l’image carrée avec `BoxFit.contain` ou `object-fit: contain`, sans l’étirer.

Les ressources actives sont `assets/branding/logo/smartdtm_logo.png` et `assets/branding/icon/smartdtm_icon.png` pour Flutter, et `backend/public/assets/branding/smartdtm_logo_2026.png` pour le site PHP. Le chemin PHP versionné évite de réutiliser l’ancien logo mis en cache. Les fichiers `losambo_connect_*` et `chbp_*` sont distincts et ne font pas partie de cette identité.

Pour régénérer les ressources après une modification autorisée du logo source :

```powershell
python scripts/generate_smartdtm_brand_assets.py
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Les deux commandes Dart régénèrent les icônes Android, iOS, Windows et Web ainsi que les écrans de démarrage. Le script Python produit aussi les icônes macOS. Après modification des ressources, reconstruire l’application et redéployer `backend/bootstrap/app.php`, `backend/app/Views/public/home.php` et le logo Web versionné.
