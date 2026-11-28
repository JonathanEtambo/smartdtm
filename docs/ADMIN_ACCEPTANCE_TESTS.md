# Recette administrative CHBP

Exécuter sur une base de test, jamais directement en production.

## Chaîne

Se connecter, créer une chaîne, compléter branding et URLs HLS, lancer le test manuel, puis vérifier `/api/v1/channels` et `/api/v1/channels/{id}/live`. Tenter d’ouvrir le même identifiant depuis un autre tenant : attendre 404/403.

## Programme

Créer une catégorie puis un programme. Créer un second programme au même créneau : la validation doit refuser le conflit. Corriger l’horaire et vérifier les programmes courant/suivant dans `/api/v1/home`.

## Rediffusion

Créer un brouillon, saisir FR/EN/RU, ajouter une URL HLS ou MP4, prévisualiser puis publier. Vérifier `/api/v1/replays` et l’application Flutter. Une publication sans URL doit être refusée.

## Utilisateur

Créer un éditeur avec mot de passe temporaire, vérifier `must_change_password`, tenter une page Utilisateurs interdite, désactiver le compte et confirmer la révocation des sessions et l’audit.

## Actualité et audit

Créer, planifier et publier une actualité. Vérifier `/api/v1/news`. Ouvrir le journal et contrôler création, modification et publication sans secret ni mot de passe.
