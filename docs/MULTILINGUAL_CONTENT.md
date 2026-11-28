# Contenus multilingues

Langues : français (`fr`), anglais (`en`) et russe (`ru`). Chaque type de contenu possède une table de traductions avec unicité contenu/langue.

Résolution publique : langue demandée, français, puis valeur vide contrôlée. Le portail indique les langues complètes/incomplètes sans bloquer les brouillons. Un paramètre tenant pourra exiger les trois traductions avant publication ou autoriser le fallback français.

Conserver les titres concis, mais ne jamais tronquer les informations critiques. MySQL utilise `utf8mb4`; les connexions PDO déclarent le même charset.
