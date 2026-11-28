# LosamboConnect — directs, sources et rediffusions

Note du 22 octobre 2026 : cette conception précède le nouveau mandat de découverte automatique YouTube. Le contrat réellement implémenté et ses limites sont décrits dans [YOUTUBE_SETUP.md](YOUTUBE_SETUP.md) ; les endpoints `/api/v2` ci-dessous restent des propositions non réalisées.

Proposition documentaire de phase 2 — 13 octobre 2026. Fondée sur [l'audit](LOSAMBO_MIGRATION_AUDIT.md) et les fichiers cités. Les endpoints, services et types marqués « cible » restent à implémenter et tester.

## 1. Écarts réels à résoudre

`CommonVideoPlayer` construit un `VideoPlayerController.networkUrl` pour HLS/MP4. Aucune intégration officielle YouTube/Facebook n'est présente. `ReplayDto` assimile certains types inconnus à MP4 ; `Channel.isLive` peut accepter `published`. L'API confond actuellement `availability_status`, `stream_status` et statut éditorial ; les pages publiques attendent parfois `live` quand la vérification produit `online`. `expireStale()` ne réalise pas l'expiration attendue. Une heure de programme et un heartbeat ne prouvent pas une émission en cours.

`StreamCheckService` doit protéger toutes ses requêtes sortantes, y compris sous-manifestes et segments : la validation de la seule URL initiale ne suffit pas. La page d'accueil contient des contenus fictifs et une prévisualisation locale présentée comme direct. Les contrats proposés ci-dessous corrigent ces ambiguïtés sans prétendre qu'ils existent déjà.

## 2. Configuration administrative des sources

Réutiliser `media_sources`, rattaché à une chaîne OU une rediffusion, avec une source principale sélectionnée explicitement. Détails des colonnes dans [la conception MySQL](LOSAMBO_DATABASE_MIGRATION.md).

| Champ logique | Règle cible |
|---|---|
| `provider` | `youtube`, `facebook`, `direct_hls`, `hosted_mp4` ; valeur inconnue refusée par un client incapable de la lire |
| `provider_media_id`, `url` | Identifiant fournisseur validé et URL canonique HTTPS ; pas de HTML iframe fourni par l'administrateur |
| Propriétaire | Tenant de session admin + chaîne ou rediffusion appartenant au même tenant |
| `rights_status`, preuve et `cache_allowed` | Droits confirmés ; cache désactivé par défaut et interdit pour les intégrations sociales |
| `enabled`, priorité principale | Une seule source sélectionnée, alternatives explicites ; pas de bascule silencieuse vers un fournisseur non validé |
| Capacité de lecture | Dérivée côté serveur : `official_embed`, `hls`, `mp4` ; jamais choisie selon la seule extension d'une page sociale |
| Secrets | Clés API et éventuels jetons hors réponse publique et hors dépôt. Ne pas demander la clé de diffusion OBS dans ce formulaire |

Créer un programme, puis une session de direct qui référence la source de la chaîne. OBS est configuré dans l'outil de production avec l'entrée du fournisseur. La configuration de l'application conserve l'identifiant de la vidéo ou l'URL de lecture, pas le secret d'ingestion. Au départ, l'admin saisit l'ID YouTube exact de chaque événement : cela évite une recherche globale répétée et l'ambiguïté du « direct courant » d'une chaîne.

## 3. Adaptateurs et compatibilité

### YouTube Live

Intégrer le lecteur officiel IFrame dans un conteneur autorisé, à sélectionner et prototyper pour Flutter. Préserver contrôles, attribution, annonces et restrictions du fournisseur ; respecter les paramètres d'origine et l'identité du client. Traiter les erreurs d'intégration et ne pas masquer une interdiction. L'API IFrame distingue notamment les vidéos non intégrables et l'absence d'identification du client ; elle ne prouve pas à elle seule l'état global d'un direct. [Référence officielle IFrame](https://developers.google.com/youtube/iframe_api_reference).

Côté PHP, `videos.list` avec IDs connus et `snippet,status,liveStreamingDetails` fournit les observations nécessaires. Pas de clé serveur dans Flutter. OAuth n'est à introduire que si une opération du compte propriétaire l'exige ; la V1 ne crée pas automatiquement de broadcasts. `actualStartTime`, `actualEndTime`, `scheduledStartTime`, `liveBroadcastContent` et `status.embeddable` sont des informations distinctes : une vidéo peut être une rediffusion après la fin du direct. [Ressource Video](https://developers.google.com/youtube/v3/docs/videos).

Le téléchargement et le cache local des vidéos YouTube sont exclus de ce projet d'intégration ; ne pas extraire leurs URL multimédias, même si l'église possède la vidéo. Pour un cache autorisé, publier séparément l'original détenu par LosamboConnect. [Politiques développeur YouTube](https://developers.google.com/youtube/terms/developer-policies).

### Facebook Live

Adaptateur réservé dans le modèle ; désactivé tant que l'intégration n'a pas passé sa recette. La documentation officielle de l'Embedded Video Player n'a pas pu être récupérée par l'outil lors de cette vérification. Ne pas déduire que toute vidéo publique, privée ou toute WebView est compatible. Référence à vérifier avec le compte réel : [Embedded Video Player](https://developers.facebook.com/docs/plugins/embedded-video-player/).

Avant activation : vérifier contenu public et intégrable, domaine/origine, restrictions d'âge/région/connexion, permissions et version Graph API éventuelles, consentement, plein écran et comportement Android. L'état automatique n'est pas promis sans endpoint autorisé testé. En l'absence d'intégration admissible, afficher une action explicite d'ouverture du lien officiel ; ne pas afficher de lecteur cassé ni un faux statut actif. Un état manuel doit être marqué comme tel, limité dans le temps et confirmé par un opérateur ; il ne bénéficie pas du niveau de confiance d'une observation fournisseur.

### HLS direct

Conserver `video_player` et les composants partagés. Fournisseur autorisé + HTTPS + hôte contrôlé ; vérifier manifeste, variantes, segments et cadence de progression. Deux observations montrant la progression de la séquence ou de la timeline sont requises avant `active`. Un manifeste joignable ne suffit pas. Un `ENDLIST` indique un flux finalisé ; il ne doit produire `ended` que dans le contexte d'une session connue. Un manifeste VOD isolé est une rediffusion, pas un nouveau direct.

Le validateur doit couvrir DNS A et AAAA, adresses locales/réservées, redirections à chaque saut, résolution relative et requêtes enfants ; vérifier l'adresse effectivement contactée pour résister au rebinding DNS. Limiter durée, taille de réponse et nombre de ressources inspectées. Ne pas permettre aux admins de transformer PHP en proxy HTTP arbitraire. Formats/codecs/variantes/seek restent à tester sur vrais appareils.

### MP4 et futurs fournisseurs

MP4 hébergé : rediffusion uniquement ; accès temporaire contrôlé puis cache Android si éligible. Nouveau fournisseur : implémenter une interface logique `normalize`, `validateRights`, `observe`, `playbackDescriptor`, `capabilities`, puis sa recette. Ne pas réutiliser sans adaptation `ManualProvider.php` comme si c'était déjà un adaptateur YouTube.

## 4. États du direct

Trois axes séparés : `editorial_status` (publication), `live_state` (session), `availability` (lecture actuellement possible). Les libellés utilisateur sont « Programmé », « En direct », « Terminé », « Indisponible ».

| État `live_state` | Preuve d'entrée | Sorties permises |
|---|---|---|
| `scheduled` | Session publiée, horaire et source valide, pas de début constaté | `active` sur observation positive ; `unavailable` sur interdiction ou observation périmée |
| `active` | YouTube confirme le live ; HLS progresse ; Facebook seulement adaptateur validé ou override explicite | `ended` sur fin attestée ; `unavailable` après pertes d'observation ou interdiction |
| `ended` | Fin attestée ou action admin auditée de clôture | Terminal pour cette session ; nouvel événement = nouvelle session |
| `unavailable` | Source bloquée, contrôle impossible, erreurs persistantes ou données trop anciennes | Retour à `scheduled`/`active` après preuve fraîche, ou `ended` après preuve de fin |

Conserver `last_confirmed_state`, `observed_at`, `last_success_at`, `valid_until`, `reason_code` et `observation_origin`. Une erreur réseau ne signifie jamais « terminé ». L'état du buffer du téléphone ne modifie pas celui de la session. Un horaire dépassé ne signifie jamais « actif ». `ended` peut coexister avec une vidéo regardable comme rediffusion, mais sa publication en rediffusion exige une décision éditoriale.

Pour l'override manuel : utilisateur, raison, durée maximale proposée de 5 minutes et trace d'audit ; clôture explicite définitive permise. À expiration, état indisponible si aucune preuve indépendante. Le client affiche le caractère manuel dans les informations de statut ; cette option ne contourne pas les droits.

## 5. Actualisation mutualisée et budget

Commande PHP cible `backend/bin/refresh-live-status.php`, exécutée chaque minute par le planificateur de l'hébergement. Elle sélectionne les sessions `next_check_at <= now`, obtient un bail atomique de 90 secondes par travail, puis réalise l'I/O hors transaction. Un jeton de bail/version empêche un ancien worker d'écraser une observation plus récente. Les baux expirés sont récupérables après arrêt. Pas de requête fournisseur déclenchée par `GET /live`.

Valeurs initiales proposées, configurables et à mesurer :

| Session | Intervalle | Validité de l'observation |
|---|---:|---:|
| Programme à plus de 6 h | 60 min | 2 h |
| Départ entre 6 h et 15 min | 5 min | 15 min |
| Départ dans 15 min ou direct actif | 1 min | 3 min |
| Échec transitoire | 1, 2, 4, 8 puis 15 min avec jitter | Ne pas prolonger la dernière validité |
| Terminée | Stopper le polling live après confirmation finale | État terminal ; disponibilité de rediffusion contrôlée séparément |

Une panne dépassant la validité donne `unavailable/stale_observation` même si le dernier état connu reste `active`. Sans exécution de cron, l'API applique aussi cette expiration à la lecture : pas de badge live permanent.

Grouper les IDs YouTube dans des appels `videos.list` selon les limites de l'API ; dédupliquer les sources référencées plusieurs fois. L'appel est documenté à 1 unité de quota. Une source interrogée chaque minute pendant 24 h représente 1 440 appels avant autres usages ; dimensionner selon le quota réellement alloué, sans le supposer illimité. [videos.list](https://developers.google.com/youtube/v3/docs/videos/list). Les ETag peuvent réduire le volume transféré, sans supposer une exonération de quota. Pas de `search.list` périodique pour découvrir les directs.

Timeouts, tentatives et plafond quotidien partagés par fournisseur. Une réponse 429 respecte `Retry-After` ; quota épuisé ouvre un circuit jusqu'à la reprise autorisée et informe l'admin. Erreur de configuration/authentification : suspendre le contrôle et alerter, sans boucle de retry rapide. Métriques : exécutions cron, âge des états, appels, erreurs, baux bloqués. PHP ne doit pas attendre entre deux sondages HLS : persister la première observation et comparer au passage suivant.

Flutter consulte seulement PHP : 30 secondes lorsque l'écran direct est visible et au premier plan, backoff sur panne, arrêt en arrière-plan et sur état terminal. `next_poll_after_seconds` permet au backend d'allonger ce délai. ETag tenant/langue/droits/version, `Cache-Control` adapté ; aucune réponse personnalisée dans un cache public. La charge fournisseur dépend des sources suivies, pas des spectateurs.

## 6. Contrats API cibles

Enveloppe conservée : `success`, `data`, `meta`, `error`. Dates UTC ISO 8601 ; langue `language=fr|en|ru` (accepter `lang` comme alias transitoire v1). Pagination explicite, bornée ; erreurs stables : 400 validation, 401 session nécessaire, 403 accès refusé, 404 contenu absent/non visible, 409 conflit, 429 quota interne. Les informations de droits ne révèlent pas l'existence d'un autre tenant.

| Endpoint cible | Contenu et contraintes |
|---|---|
| `GET /api/v2/channels/{slug}/live` | Session publiée du tenant configuré, statut frais ou dégradé, source lisible ; pas de clé fournisseur |
| `GET /api/v2/replays` et `/{id}` | Métadonnées, source typée, droits effectifs, pagination ; mêmes filtres publication/tenant sur liste, détail et recherche |
| `GET /api/v2/home` | Programme réel, direct réel, dernières rediffusions ; listes vides honnêtes ; « populaire » seulement si mesure réelle définie |
| `GET /api/v2/search` | Résultats typés (chaîne/programme/rediffusion), pas une projection titre/id envoyée à un DTO complet |
| `POST /api/v2/replays/{id}/playback-access` | Vérifie à nouveau visibilité, dates et droits ; réponse temporaire pour MP4 privé avec `expires_at`, support Range et version d'asset |
| `POST /api/v2/replays/{id}/offline-grant` | Futur lot cache seulement ; manifeste signé et autorisation bornée, jamais pour YouTube/Facebook |

Exemple conceptuel, non réponse existante :

```json
{
  "success": true,
  "data": {
    "session_id": 42,
    "live_state": "active",
    "availability": "available",
    "observed_at": "2026-10-13T09:00:00Z",
    "valid_until": "2026-10-13T09:03:00Z",
    "observation_origin": "provider",
    "reason_code": null,
    "source": {
      "id": 7,
      "provider": "youtube",
      "provider_media_id": "<identifiant_valide>",
      "playback_kind": "official_embed",
      "cache_allowed": false
    }
  },
  "meta": {"next_poll_after_seconds": 30},
  "error": null
}
```

L'API v1 reste réservée aux formes que ses clients comprennent, avec les mêmes corrections de filtrage et d'accès. Le DTO v2 échoue explicitement sur un type inconnu ; aucune coercition externe→MP4. Ne pas servir des URL MP4 temporaires expirées depuis le cache JSON existant : stocker l'identité de source et demander un nouvel accès au démarrage.

## 7. Rediffusions : parcours administratif complet

1. Créer un brouillon avec titre/traductions, description, chaîne, programme facultatif, catégories/tags et date de diffusion. Vérifier chaque relation dans le tenant courant.
2. Choisir une source externe autorisée (ID/URL normalisés, lecteur officiel ou HLS autorisé) OU téléverser un MP4 détenu par LosamboConnect vers une zone privée de préparation. Pas d'import serveur d'URL distante arbitraire.
3. Vérifier droits, type réel, taille, intégrité, durée et compatibilité de lecture. L'upload actuel de 50 Mo ne suffit pas à garantir le traitement d'un culte ; relever les plafonds seulement après mesure de l'hébergement. Un upload interrompu reste non publiable et nettoyable.
4. Gérer miniature, bannière, ordre éditorial, publication et expiration. Les miniatures uploadées doivent être décodées/réencodées ; aucune URL privée signée dans une page publique. Pas d'import de miniature distante côté serveur sans protection SSRF.
5. Prévisualiser avec le même chemin de lecture que l'application, puis publier. Distinguer horaire de publication et heure du culte ; `published_at` futur n'est jamais visible immédiatement.
6. Modifier métadonnées et traductions dans une transaction. Remplacer le fichier crée une nouvelle version immutable, invalide les accès et futurs caches de l'ancienne selon leur durée autorisée. Un échec de validation laisse l'ancienne version opérationnelle.
7. « Supprimer » archive et renseigne `deleted_at` ; interdit les nouveaux accès et retire du catalogue. Purger physiquement après délai de rétention validé, références nulles et sauvegarde vérifiée. Une suppression en DB n'efface pas une vidéo externe chez son fournisseur et ne révoque pas instantanément un cache hors ligne.

`ReplayController.php` devra gérer édition/publication/archivage de façon cohérente avec `CrudController.php`, qui ne met pas aujourd'hui à jour toutes les traductions. Conserver les tables `replays`, `replay_translations`, `categories`, `tags`, `replay_tags` et `programs`. Ne pas ressusciter `ReplayRepository.php` sans corriger son absence de filtre tenant.

## 8. Tests et conditions d'acceptation

- Tests unitaires : mapping fournisseur, transitions, dates UTC, staleness, baux concurrents, budget et backoff, droits et sources inconnues.
- Tests PHP isolés : liste/détail/home/recherche cohérents, relations inter-tenant refusées, publication/expiration, URL temporaire expirée, contrôles Range et SSRF à chaque niveau.
- Tests Flutter : aucun badge actif basé uniquement sur l'horaire ; écran hors ligne ; type inconnu ; erreurs d'intégration ; pagination ; aucune donnée de démonstration en mode production.
- Recette Android réelle : live YouTube autorisé puis interdit, réseau perdu/repris, rotation/plein écran/retour, source HLS adaptative, fin attestée, MP4 seek ; aucune compatibilité déclarée avant preuve.
- Test de charge : plusieurs lecteurs provoquent une hausse des appels PHP mais pas du nombre de contrôles fournisseur ; arrêt de cron entraîne une indisponibilité explicite dans la fenêtre configurée.
- Facebook reste désactivé si sa recette échoue. Le lancement de YouTube/HLS ne dépend pas de l'activation de Facebook.
