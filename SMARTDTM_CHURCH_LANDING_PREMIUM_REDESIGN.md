# SmartDTM / Église DTM — refonte de l’accueil public

État au 30 novembre 2026 : **implémenté et vérifié localement ; déploiement et recette sur Hostinger à faire**. La production `https://live.fermekilo6.com/` n’a pas été modifiée. Depuis cet environnement, sa résolution DNS a échoué ; aucune donnée ni capture de production n’a pu être vérifiée.

## Audit et défauts constatés

- La route `GET /` de `backend/public/index.php` assemble déjà les données de l’église, du contact, des annonces publiées, des programmes à venir, des directs, des rediffusions vérifiées et des playlists VOD. La refonte conserve cette route, ses repositories, les API et la base existante.
- L’ancien template `backend/app/Views/public/home.php` avait une composition assez simple, sans vraie scène 3D ni menu mobile repliable. Le CSS public existant ne chargeait aucun composant Bootstrap, même si Bootstrap 5 figurait dans le cahier des charges.
- Deux adresses distinctes étaient affichées : une adresse écrite dans le template et celle du contact administratif. La nouvelle vue n’affiche que `church_contacts.address`. Cette valeur doit être confirmée dans l’administration avant la recette publique.
- Des noms de réseaux sociaux étaient affichés sans URL confirmée. Ils ne sont plus présentés comme des liens. Aucune carte n’est intégrée tant que l’adresse n’est pas confirmée.
- Des playlists publiées pouvaient avoir `video_count=0`. La nouvelle vue les masque. La sélection des vidéos réellement publiées et disponibles reste celle de `ContentRepository` et `VodPlaylistRepository`.
- Les trois horaires récurrents sont repris de l’ancien template : lundi 17h30–18h30, samedi 16h30–18h30, dernier vendredi du mois 22h00–à l’aube. Ils ne sont pas convertis en événements fictifs. Une confirmation éditoriale reste nécessaire.
- Les photographies authentiques et le logo propre de l’église ne sont pas disponibles dans le dépôt ni dans les données de production accessibles ici. La vue utilise `tenants.logo` quand il est renseigné et sûr, puis le logo SmartDTM existant. Aucun visuel fictif n’a été présenté comme une photo réelle.

## Réalisation

- Hero « DTM — Divine Experience », navigation translucide puis opaque au défilement, menu tactile et clavier, accès SmartDTM, sections éditoriales pour l’église, les cultes, les programmes, les directs, les annonces, les médias, l’application et le contact.
- Scène 3D CSS sur ordinateur avec `perspective`, `preserve-3d`, `translate3d`, rotations et inclinaison légère au pointeur. Sous 900 px, la scène est simplifiée pour éviter le croisement des couches sur tablette et mobile.
- Carrousel d’annonces 3D avec boutons, flèches clavier, geste tactile, indicateur de progression, pause après interaction, hors écran et onglet inactif. Apparitions au défilement avec `IntersectionObserver` et respect de `prefers-reduced-motion`.
- Programmes absents : état compact sans fausse date. Médias absents : section masquée et action SmartDTM renvoyant vers le contact. Playlist sans vidéo lisible : masquée.
- Les cartes VOD pointent vers le lien de partage existant quand `share_url` est fourni, sinon vers `/videos/{id}`. Les playlists pointent vers `/playlists/{id}`. Le template n’insère jamais d’URL MP4 dans le HTML. Les protections des routes de détail et la configuration `SMARTDTM_SECURE_MEDIA` restent celles du serveur.
- Contact et logo alimentés par le repository existant ; les URL d’images et d’actions affichées sont validées, les textes échappés. Aucun script externe, moteur 3D ni nouvelle API. Bootstrap 5.3.9 est servi localement : son SHA-384 correspond à la valeur publiée dans la [documentation officielle](https://getbootstrap.com/docs/5.3/getting-started/introduction/). Le JavaScript Bootstrap n’est pas chargé car le menu et le carrousel utilisent du JavaScript natif.
- Images hors écran chargées avec `loading="lazy"`, script différé, typographie Montserrat existante, titres et description SEO, Open Graph, lien d’évitement et focus visible.

## Fichiers du jalon

| Fichier | Rôle |
| --- | --- |
| `backend/app/Views/public/home.php` | Nouvelle vue de l’accueil ; seul template métier modifié pour ce jalon. |
| `backend/public/assets/smartdtm-landing.css` | Design et responsive de l’accueil. |
| `backend/public/assets/smartdtm-landing.js` | Navigation, interactions et carrousel. |
| `backend/public/assets/bootstrap-5.3.9.min.css` | Bootstrap 5 local, vérifié par SHA-384. |
| `backend/tests/public_home.php` | Contrôles du rendu et des liens médias. |
| `backend/tests/fixtures/landing_preview_router.php` | Prévisualisation locale uniquement ; ses contenus de test ne doivent pas être déployés. |
| `backend/tests/fixtures/capture_landing.mjs` | Mesures, interactions et captures Chrome/Edge locales. |
| `backend/tests/artifacts/` | Captures de recette locale, sans données de production. |

Les nombreuses autres modifications Git préexistantes ont été préservées. Aucune migration, modification Flutter, API, admin, paiement ou Losambo Connect n’a été effectuée par ce jalon.

## Vérifications effectuées

| Vérification | Résultat |
| --- | --- |
| `php -l` sur la vue, le test et le routeur de prévisualisation | 3 réussites. |
| `php backend/tests/public_home.php` | Réussi : état mono-église, configuration absente, filtrage playlist vide, échappement/URL, lien de partage, absence de MP4 brut. |
| `node --check` sur les deux scripts JS | Réussi. |
| HTTP local `/`, Bootstrap, CSS, JS, logo | Cinq réponses 200 sur `127.0.0.1:8181`. |
| Chrome et Edge à 320, 360, 390, 430, 768, 1024, 1280, 1440 et 1920 px | Aucun débordement horizontal mesuré. À partir de 768 px, `scrollWidth` est inférieur de 15 px à `innerWidth` à cause de la barre verticale. |
| Menu mobile | `aria-expanded` passe de `false` à `true`, puis revient à `false` après sélection. |
| Carrousel avec trois annonces **de test local** | Bouton suivant : diapositive 0 → 1 ; geste tactile simulé : 1 → 2. Les 16 éléments à révélation ont été affichés après défilement ; aucune exception JavaScript captée. |
| Suite `php backend/tests/run.php` | 16/17 réussites ; échec de `pending external channel fields validate`, hors des fichiers modifiés par ce jalon. Il faut diagnostiquer cette divergence séparément avant d’affirmer une non-régression backend complète. |

Captures de la page réellement exécutée **en local** : [Hero Chrome 1440](backend/tests/artifacts/landing_emulated_1440.png), [Hero Chrome 390](backend/tests/artifacts/landing_emulated_390.png), [Hero Chrome 320](backend/tests/artifacts/landing_emulated_320.png), [Tablette Chrome 768](backend/tests/artifacts/landing_emulated_768.png), [Hero Edge 1440](backend/tests/artifacts/landing_edge_1440.png), [Page complète avec contenus de test](backend/tests/artifacts/landing_full_fixture_1440.png). La capture complète contient explicitement des annonces, une vidéo et une playlist **fictives de fixture**, jamais injectées dans la production.

Une revue visuelle locale a conduit à corriger le menu mobile empilé par l’ancien CSS et le chevauchement des couches 3D à 768 px. Aucune note 9/10, Lighthouse ou validation multi-navigateurs complète n’est revendiquée sans recette des vrais contenus. Firefox, Safari, la production et les liens médias réels n’ont pas été vérifiés ici.

## Données éditoriales à confirmer

1. Adresse officielle unique dans le contact administratif ; retirer toute adresse ancienne de l’administration si elle n’est plus valide.
2. Horaires des trois cultes. Les valeurs viennent du précédent template, sans source structurée de calendrier récurrent.
3. Logo propre de l’église et photographies authentiques, si disponibles dans la configuration actuelle.
4. Titres/descriptions/miniatures des annonces, programmes et vidéos publiés ; éliminer les textes provisoires dans l’administration, sans suppression automatique.
5. URL sociales officielles, coordonnées de carte et fichiers d’installation SmartDTM avant leur affichage public.

## Déploiement Hostinger et recette

1. Sauvegarder le template `backend/app/Views/public/home.php` actuellement en production. Copier les **quatre fichiers de la section ci-dessus** (`home.php` et les trois fichiers de `backend/public/assets/`) à leurs emplacements homologues sur Hostinger. Ne pas copier `backend/tests/fixtures` ni les captures. Ne pas lancer de migration.
2. Contrôler que `GET /` et `GET /assets/bootstrap-5.3.9.min.css`, `/assets/smartdtm-landing.css`, `/assets/smartdtm-landing.js` renvoient 200. Recharger sans cache. Vérifier l’absence d’erreur PHP et JavaScript.
3. Sur les vraies données : confirmer logo, adresse, trois horaires, annonces publiées, programmes à venir, directs, vidéos et playlists non vides. Tester un lien `/v/{code}` quand `share_url` existe, un lien `/videos/{id}` et une playlist `/playlists/{id}` selon la configuration serveur. Vérifier que les règles de lecture/téléchargement sécurisé continuent à s’appliquer.
4. Tester Android/iPhone, tablette, Chrome, Edge, Firefox et Safari selon les appareils disponibles, menu clavier/tactile, carrousel, mode mouvements réduits et zoom. Mesurer ensuite Lighthouse mobile et corriger les écarts observés.
5. En cas de retour arrière, restaurer seulement le template sauvegardé ; les trois nouveaux assets peuvent rester inutilisés. Aucune donnée n’a besoin d’être restaurée.
