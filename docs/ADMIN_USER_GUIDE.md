# Guide du portail CHBP

Connectez-vous sur `/admin/login`. Après un mot de passe temporaire, changez-le immédiatement. Le menu dépend des permissions du rôle.

- **Chaînes** : renseigner identité, langues, fuseau et URLs HLS/Web. Utiliser « Tester le flux » ; une playlist valide commence par `#EXTM3U`.
- **Programmes** : choisir chaîne, catégorie, horaires et traductions. Le serveur refuse les chevauchements actifs. La vue calendrier complète la liste chronologique.
- **Rediffusions** : utiliser de préférence une URL HLS/MP4 externe, ajouter miniature, disponibilité, traductions puis publier ou planifier.
- **Actualités** : créer résumé et contenu FR/EN/RU, prévisualiser puis publier.
- **Traductions** : la publication peut accepter le fallback français selon le paramètre du tenant.
- **Utilisateurs** : affecter un rôle, désactiver ou réinitialiser. Aucun ancien mot de passe n’est affiché.
- **Journaux** : filtrer par utilisateur, action, module, date et tenant.

Les actions sensibles nécessitent une confirmation et un jeton CSRF valide.
