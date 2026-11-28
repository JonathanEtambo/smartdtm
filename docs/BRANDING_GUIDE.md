# Guide de marque CHBP

## Identité

Le logo officiel est le monogramme circulaire bleu et or fourni dans `src/images/logo1.png`. Il est toujours affiché avec `BoxFit.contain`, sans déformation. `ChbpLogo` est le composant Flutter canonique. Roboto/typographie système Material assure la compatibilité latin et cyrillique.

## Palette

- Or premium `#D4AF37` : détails institutionnels et accents rares.
- Or mat `#C5A059` : séparateurs secondaires.
- Bleu nuit `#0A192F` : fond sombre, lecteur, navigation.
- Bleu royal `#1E40AF` : actions du thème clair.
- Cyan `#00F0FF` : actions/éléments actifs et progression.
- Direct `#E53935`, succès `#22C55E`, avertissement `#F59E0B`, erreur `#EF4444`.

Le gradient premium va de `#0F2027` à `#203A43` puis `#2C5364`, haut-gauche vers bas-droite. Il est réservé au splash, aux zones premium et aux fallbacks.

## Composants

Rayons : 10/16/24/32 px. Espacements : 4/8/16/24/32/48 px. Les cartes utilisent une bordure légère et une ombre seulement pour les zones majeures. Le cyan porte l’action ; l’or ne concurrence jamais la navigation. Le badge rouge est réservé au direct et inclut icône plus libellé, afin que la couleur ne soit pas le seul signal.

`TenantBrandingConfig` permet de remplacer logo, icône, nom, vidéo et couleurs sans réécrire les widgets.
