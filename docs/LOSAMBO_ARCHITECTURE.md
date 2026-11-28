# LosamboConnect — architecture cible

Note du 22 octobre 2026 : proposition de phase 2 conservée. Pour le jalon YouTube désormais implémenté (découverte automatique, tables dédiées et routes `/api/youtube`), la référence est [YOUTUBE_INTEGRATION_REPORT.md](YOUTUBE_INTEGRATION_REPORT.md). Les autres documents de phase 2 cités ci-dessous constituent encore des livrables prévus, pas des implémentations existantes.

État : proposition de phase 2, 13 octobre 2026. Aucune implémentation ni compatibilité supplémentaire validée. Référence : [audit réel](LOSAMBO_MIGRATION_AUDIT.md), dépôt à `f6a200bda89e236a8aee971f98959b53dbe2e487`. Les noms de nouveaux fichiers désignent des créations futures.

## 1. Décision d'ensemble

Conserver Flutter, Riverpod, GoRouter, PHP/PDO/MySQL et l'administration existante. Pour la première église, utiliser le tenant existant explicitement configuré ; conserver l'isolation des données déjà structurées par tenant. Ne pas créer un second système d'organisations ni un microservice par église.

Architecture cible recommandée : OBS publie directement vers YouTube Live, Facebook Live si autorisé, ou un fournisseur HLS. Le backend conserve les informations éditoriales, contrôle les autorisations et agrège les états. La vidéo passe du fournisseur au lecteur officiel ou au lecteur HLS, sans traverser PHP. Les rediffusions MP4 propres sont servies par un stockage privé via des accès temporaires ; Android pourra en conserver un cache chiffré. MediaMTX, Node et Python ne sont pas nécessaires à ce périmètre cible. Leur retrait reste un chantier séparé et conditionnel.

```mermaid
flowchart LR
  OBS[OBS ou encodeur équivalent] --> YT[YouTube Live]
  OBS --> FB[Facebook Live sous conditions]
  OBS --> HLS[Fournisseur HLS]
  Admin[Administration PHP] --> DB[(MySQL)]
  Admin --> Store[Stockage MP4 privé et miniatures]
  Cron[Tâche PHP périodique] --> YT
  Cron --> HLS
  Cron --> DB
  DB --> API[API PHP : catalogue, états, autorisations]
  API --> Flutter[Client Flutter]
  YT --> Embed[Lecteur officiel intégré]
  FB --> Embed
  Embed --> Flutter
  HLS --> Player[Lecteur vidéo partagé]
  Store --> Player
  Player --> Flutter
  Player --> Cache[Android : cache chiffré privé]
```

Facebook n'est pas relié à un contrôle d'état automatique dans ce schéma : ce raccordement attend la vérification des API et permissions réellement disponibles pour le compte. Une publication simultanée vers plusieurs plateformes est une capacité de production distincte ; elle n'est pas fournie par cette migration.

## 2. Frontières et composants réutilisés

| Domaine | Existant constaté | Cible et limite |
|---|---|---|
| Navigation | `lib/app/app.dart`, `lib/features/home/presentation/screens.dart` | Conserver routes et coque ; extraire progressivement l'accueil, le programme et les rediffusions en écrans testables |
| Chaîne de l'église | `channels`, traductions, `channel_repository.dart`, `channel_screens.dart` | Conserver ; une chaîne éditoriale peut changer de fournisseur. Supprimer seulement l'agrégation IPTV |
| Direct | `ChannelStreamingService.php`, programmes, heartbeat, lecteur HLS | Ajouter source explicite et session de direct ; séparer publication, observation du fournisseur et lecture locale |
| Vidéo | `common_video_player.dart`, plein écran, politique de lecture | Conserver contrôles, reprise et cycle de vie pour HLS/MP4 ; introduire un aiguillage vers les lecteurs officiels pour les URL sociales |
| Rediffusions | `replays`, traductions, catégories, tags, `ReplayController.php` | Étendre le CRUD réellement incomplet ; une rediffusion éditoriale possède une source principale et éventuellement des sources alternatives |
| Droits | Session d'administration, `Permission.php`, tenant | Corriger les vérifications ; pas d'authentification fidèle ni d'abonnement constatés. Les contenus restreints restent non servis tant qu'un accès lecteur n'est pas conçu et validé |
| Données locales | SharedPreferences, cache JSON, progression | Conserver préférences et historique ; déplacer seulement les futurs octets vidéo et l'index de cache vers un module natif privé |
| Présence | `LiveViewerService.php`, `live_engagement_service.dart` | Facultative ; découpler des langues/sous-titres. Mesure des utilisateurs de l'application uniquement |
| Traductions éditoriales | Tables `*_translations`, `LocalizedText` | Conserver français/anglais/russe. Le retrait du sous-titrage ne retire pas la localisation de l'application |

Chemins backend de ce tableau relatifs à `backend/app/Services/`, `Controllers/Admin/` ou `Middleware/` selon leur nom ; le [plan](LOSAMBO_IMPLEMENTATION_PLAN.md) fournit les chemins exacts d'intervention.

## 3. Décisions techniques proposées

1. **Distribution externe du direct.** YouTube est le premier adaptateur à prototyper, avec son lecteur officiel. Les restrictions d'intégration, la connectivité et les droits du compte sont des critères d'acceptation, pas des acquis. Aucune extraction de flux YouTube/Facebook pour `video_player`.
2. **HLS générique conservé.** Une URL HTTPS autorisée utilise le lecteur partagé. L'application ne dépend pas du logiciel ayant produit le manifeste. Pas d'exigence RTMP, WebRTC ou DASH dans la première version.
3. **Backend unique.** PHP pour API, administration et commande de rafraîchissement lancée par cron. MySQL pour catalogue et observations. Pas de Redis, broker ni processus Node ajouté pour ce besoin.
4. **Sources typées.** `youtube`, `facebook`, `direct_hls`, `hosted_mp4` sont des valeurs extensibles, indépendantes de l'ancien `video_type`. Le serveur décide de l'éligibilité ; le client refuse les capacités inconnues au lieu de deviner `mp4`.
5. **Contrat de transition.** Introduire `/api/v2` pour les descripteurs de sources et les états fiables. Maintenir `/api/v1` avec corrections de sécurité et données HLS/MP4 compatibles ; ne jamais y injecter une URL de page YouTube comme flux vidéo. Les anciens clients pourront ne pas voir une nouvelle source sociale ; prévoir leur mise à jour avant bascule.
6. **Stockage MP4 privé.** Aucun nouvel original sous `backend/public/uploads/replays`. Première réalisation : espace hors racine web sur l'hébergement actuel, si les réponses HTTP Range et le débit sont démontrés. Alternative : stockage objet privé avec URL signée et CDN compatible, seulement après choix du fournisseur et validation des coûts. Les miniatures destinées au public peuvent être publiques après validation et traitement d'image.
7. **Cache Android limité.** MP4 hébergés avec droits confirmés, accord de cache et version immuable uniquement. Le chiffrement local protège les fichiers au repos ; il ne rend ni une URL publique secrète ni un appareil compromis sûr. Voir [conception du cache](LOSAMBO_SECURE_CACHE_DESIGN.md).
8. **Migration additive.** Réutiliser les tables ; conserver les colonnes historiques pendant la transition. Aucun `DROP`, aucune réécriture de migration déjà numérotée. Voir [base de données](LOSAMBO_DATABASE_MIGRATION.md).

## 4. MediaMTX : peut être retiré sous conditions

**Rôle constaté.** `streaming/mediamtx.yml` reçoit du RTMP sur 1935 et expose HLS localement sur 8888 ; scripts Windows pour démarrer, publier une vidéo test et arrêter ; exemple de tunnel Cloudflare. Le heartbeat indique un état sans prouver que les segments progressent. La bibliothèque Flutter ne lance pas MediaMTX.

**Dépendances.** Sources configurées avec ces URL, scripts `streaming/`, exemples et documentation OBS/tunnel ; `lib/core/config/stream_config.dart` et le provider de démonstration dans `environment_providers.dart`. Le lecteur utilise surtout les URL retournées par l'API. `media_url_resolver.dart` comporte une adaptation `trycloudflare.com`. Les programmes, rediffusions HLS et compteurs PHP ne nécessitent pas MediaMTX en tant que logiciel, mais une source précise peut encore dépendre de son hébergement.

**Décision cible.** Retrait souhaité de l'infrastructure standard : OBS → fournisseur → client. Le besoin de recevoir soi-même RTMP, de redistribuer un flux privé, d'enregistrer côté serveur ou d'assurer un secours local pourrait justifier de le garder comme option ; ces besoins ne sont pas établis par les fichiers. La documentation MediaMTX confirme son rôle de réception de publications, dont OBS : [publication MediaMTX](https://mediamtx.org/docs/features/publish).

**Conditions de retrait.** Inventorier les URL réellement utilisées en préproduction puis production avec autorisation ; identifier rediffusions, encodeurs et consommateurs hors application ; remplacer toutes les sources actives ; tester l'encodeur et le lecteur sur le fournisseur choisi ; maintenir une procédure de retour et une période d'observation convenue. L'absence d'appel direct dans Flutter ne démontre pas l'absence d'usage réel du serveur.

**Conséquences.** Perte du point d'entrée RTMP local, du HLS qu'il fabrique, des scripts et du tunnel associé. Ne pas couper un domaine entier s'il sert aussi d'autres contenus. Le heartbeat MediaMTX devient inutile pour les sources migrées ; un adaptateur de statut fournisseur le remplace. Ni une page YouTube ni une URL RTMP ne remplace directement une URL HLS dans l'ancien lecteur.

## 5. Node.js : indépendant de la vidéo, retrait recommandé en V1

**Rôle constaté.** `realtime-gateway/src/gateway.js` et `server.js` : WebSocket, présence/réactions en mémoire par chaîne, diffusion de messages de sous-titres ; `src/subtitles/providers.js` raccorde ces messages. Pas de transcodage ni de transport des octets vidéo.

**Dépendances.** Trois fichiers `lib/features/realtime/`, panneau de `channel_screens.dart`, options `enableRealtime`/URL et réactions de `app_config.dart`. Les modèles de sous-titres ont également une dépendance vers `realtime_models.dart`. La présence PHP est un autre chemin. Le flag temps réel est désactivé par défaut dans le code ; ce n'est pas une observation de production.

**Décision cible.** Pas de passerelle Node en V1. Retirer ultérieurement le panneau des réactions et la présence WebSocket, après validation de cette perte fonctionnelle. Conserver éventuellement le compteur PHP déjà présent, sans recréer un protocole temps réel uniquement pour lui. Les interactions des lecteurs officiels restent soumises à leurs possibilités ; elles ne constituent pas un remplacement garanti du panneau actuel.

**Conditions et conséquences.** Désolidariser d'abord les modèles de sous-titres, terminer le retrait du sous-titrage, vérifier les clients encore connectés et la politique de mise à jour. Retirer ensuite le client WebSocket et le service dans un lot dédié. Si les réactions natives deviennent un besoin validé, conserver provisoirement Node et revoir authentification, stockage, charge et comptage : le retrait des sous-titres seul n'oblige pas à retirer Node.

## 6. Exploitation économique et maintenable

- Réutiliser l'hébergement PHP/MySQL, sauvegardes SQL et fichiers, TLS, logs et cron. Vérifier cron, espace privé, bande passante, limites d'upload et support Range avant engagement d'hébergement.
- Ne pas faire de transcodage vidéo synchrone dans une requête PHP. Préparer au départ les MP4 compatibles et optimisés pour lecture progressive hors requête web ; un encodeur serveur sera un besoin ultérieur à chiffrer.
- Mesurer stockage en Go, volume sortant, durée moyenne et nombre de lectures. Exemple de calcul, sans tarif inventé : octets diffusés ≈ débit moyen en bit/s × secondes regardées / 8. Comparer devis d'hébergement et stockage objet sur cette base.
- État fournisseur mutualisé par source ; budget d'appels, dernière réussite, erreurs et âge des observations visibles par l'administration. Les requêtes des fidèles ne déclenchent pas d'appels externes.
- Sauvegardes avec restauration de la base et des originaux testée sur environnement isolé. Ne pas considérer un dump SQL sans fichiers comme une sauvegarde vidéo.

## 7. Identité et compatibilité à préserver

Renommer l'affichage vers LosamboConnect dans un lot ultérieur. Préserver au départ `chbp_connect`, applicationId Android `cd.chbp.connect`, Bundle IDs, clés `chbp.*`, cookie d'administration, namespace PHP, noms de base, domaines et IDs externes. Un renommage technique nécessite une stratégie de continuité des installations et des données ; ce n'est pas un remplacement global de texte.

Android est la première plateforme de validation du cache et des lecteurs. La présence des dossiers iOS, macOS, Windows, Linux et web n'est pas une preuve de compatibilité. WebView, intégration officielle, codecs et cycle de vie doivent être testés sur chaque cible annoncée. Aucune nouvelle dépendance n'est sélectionnée définitivement en phase 2.

## 8. Portes de validation

La phase 3 proposée est la stabilisation sécurité/API/tests/accueil, avant tout nouveau lecteur. Cela affine l'ordre de l'audit conformément à la demande de corrections préalables. La suite est : contrats et base additive → sources et direct → rediffusions privées → retrait des fonctionnalités abandonnées → prototype et livraison du cache Android → identité et recette de diffusion. Les retraits d'infrastructure exigent leurs propres preuves d'absence de dépendances.

Les critères précis et fichiers sont dans le [plan d'implémentation](LOSAMBO_IMPLEMENTATION_PLAN.md). Le présent dossier ne donne pas autorisation d'exécuter ces phases.
