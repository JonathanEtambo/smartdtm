# Checklist de test streaming

- [ ] OBS publie vers MediaMTX et le manifeste local contient `#EXTM3U`.
- [ ] Le domaine fixe répond depuis les données mobiles.
- [ ] Arrêt OBS : lecteur stable, heartbeat expiré en moins de 120 s, UI hors ligne.
- [ ] Redémarrage Windows : même domaine, scripts sans doublons.
- [ ] API : enveloppe JSON, cache 30 s, aucune donnée sensible.
- [ ] Flutter : liste, lecture, plein écran, erreur réseau, retry, cache et dispose.
- [ ] Charge mesurée successivement avec 3, 5 et 10 appareils : CPU, RAM, débit montant, latence, coupures et température consignés.

Ne cocher que les tests réellement réalisés. Ne pas déduire une capacité maximale d'un test local.
