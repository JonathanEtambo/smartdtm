# Contrat API CHBP v1

Base : `/api/v1`. Toutes les réponses utilisent `success`, `data`, `meta` et `error`. Une erreur ne contient jamais de SQL ni de chemin serveur.

Le tenant est identifié par le paramètre contrôlé `tenant_id`, avec le tenant 1 comme configuration par défaut. Le portail n’accepte jamais ce paramètre pour les rôles ordinaires : il utilise exclusivement le tenant de session. `/health` expose seulement l’état API/base, sans version ni configuration.

Routes publiques : `GET /config`, `/home`, `/channels`, `/channels/{id}/live`, `/programs`, `/replays`, `/categories`, `/news`, `/search?q=`. Paramètres communs : `tenant_id`, `language=fr|en|ru`, `page`, `per_page` (maximum 100), `channel_id`, `date`.

Succès : `{"success":true,"data":{},"meta":{},"error":null}`. Erreur : `{"success":false,"data":null,"meta":{},"error":{"code":"RESOURCE_NOT_FOUND","message":"La ressource demandée est introuvable."}}`.

`/home` agrège tenant, chaîne, direct, programmes courant/suivant, rediffusions, programmes du jour, catégories et actualités. `continue_watching` vaut `null` tant que l’authentification mobile n’existe pas. Les traductions utilisent langue demandée → français → chaîne vide. Ce contrat conserve les champs attendus par les DTO Flutter existants.
