# Phase 2.2 — UI et plein écran

## Audit

La capture physique montrait un direct fonctionnel, mais sans agrandissement, avec une action pause très dominante, cinq libellés de navigation encombrants et des informations d’émission peu hiérarchisées. Le contrôleur était correctement libéré, mais aucun cycle plein écran n’existait.

## Réalisation

- lecteur 16:9, badge direct et action plein écran ;
- route plein écran réutilisant le contrôleur existant ;
- paysage immersif et restauration systématique du portrait ;
- retour Android géré par `PopScope` ;
- contrôles animés et masqués automatiquement ;
- aucune progression VOD sur le direct ;
- navigation à cinq icônes avec labels sémantiques et tooltips ;
- écran Direct réorganisé ;
- espacements normalisés dans `AppSpacing` ;
- traductions françaises, anglaises et russes.

## Limites

Le changement automatique de qualité et les pistes audio multilingues restent hors périmètre.
