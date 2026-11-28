# Architecture multichaîne CHBP

CHBP conserve un catalogue central dans `channels`. Les chaînes `owned` utilisent CHBP/MediaMTX, tandis que les chaînes `partner` et `external_public` fournissent directement leur URL HLS au lecteur Flutter. L'API transporte les métadonnées et ne proxifie pas la vidéo externe.

## Publication et droits

Une chaîne publique doit cumuler `status=published`, `is_visible=1` et un droit `owned`, `authorized` ou `verified_public`. `pending_review` et `blocked` sont exclus du catalogue et du détail publics.

Un fournisseur implémente `ExternalChannelProviderInterface`. `ExternalChannelImportService` enregistre chaque import en brouillon, invisible et `pending_review`. L'administrateur contrôle ensuite ses métadonnées et droits. `ManualProvider` est le premier connecteur contrôlé ; un futur connecteur IPTV-org utilisera la même interface et ne sera jamais appelé directement par Flutter.

## Sécurité et disponibilité

Les sources externes acceptent uniquement HTTPS et HLS `.m3u8`. La validation refuse localhost, `.local`, les IP privées/réservées et les domaines non résolus. Le contrôle HLS refuse les redirections et sonde un manifeste puis un segment. Le serveur met à jour `availability_status`, `last_checked_at` et `last_online_at` sans supprimer les chaînes indisponibles.

## API et Flutter

`GET /api/v1/channels` accepte `country`, `language`, `category`, `source_type` et `featured`. La réponse omet les droits internes et les données de validation. Flutter conserve son cache et son lecteur partagé. Direct regroupe dynamiquement les chaînes à la une, RDC, internationales et par catégorie. Programmes et rediffusions restent distincts.

## Limites

Cette phase ne charge aucun catalogue massif et n'ajoute aucune donnée fictive. Les suites possibles sont un connecteur IPTV-org limité, un ordonnanceur de health checks, l'EPG externe, les radios, FAST, Smart TV et analytics.
