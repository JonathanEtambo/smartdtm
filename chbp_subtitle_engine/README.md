# CHBP Subtitle Engine

Service FastAPI indépendant. Un worker traite une chaîne et diffuse ses segments à tous les abonnés WebSocket. Le moteur ne modifie ni MediaMTX ni le pipeline HLS Flutter.

## Installation locale

Python 3.11+ et FFmpeg doivent être disponibles dans le `PATH`.

```powershell
cd chbp_subtitle_engine
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
Copy-Item .env.example .env
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

`MOCK_SUBTITLES=true` valide l’API, le WebSocket, l’UI, les langues et la reconnexion sans FFmpeg/Whisper. Pour le mode réel, définir `MOCK_SUBTITLES=false`, installer FFmpeg, puis régler `WHISPER_MODEL`, `WHISPER_DEVICE` et `WHISPER_COMPUTE_TYPE`. Faster-Whisper est chargé paresseusement une seule fois et réutilisé.

## API et WebSocket

- `GET /api/v1/health`
- `GET /api/v1/channels`
- `POST /api/v1/subtitles/start`
- `POST /api/v1/subtitles/stop`
- `GET /api/v1/subtitles/status/{channel_id}`
- `WS /ws/subtitles/{channel_id}`

```powershell
Invoke-RestMethod http://localhost:8000/api/v1/subtitles/start -Method Post -ContentType application/json -Body '{"channel_id":"rtnc","source_language":"auto","target_languages":["fr","en","ru"]}'
```

En mode réel, ajouter `stream_url` et autoriser explicitement son hôte avec `ALLOWED_STREAM_HOSTS`. Les URL non HTTP(S), non HLS et les hôtes absents de cette liste sont refusés. En production, la prochaine étape est de résoudre l’URL côté serveur depuis le backend CHBP à partir du seul `channel_id`.

## Flutter

Le flag est désactivé par défaut afin de conserver le comportement existant.

```powershell
flutter run --dart-define=USE_REMOTE_SUBTITLE_ENGINE=true --dart-define=SUBTITLE_API_BASE_URL=http://10.0.2.2:8000 --dart-define=SUBTITLE_WS_BASE_URL=ws://10.0.2.2:8000
```

Sur Windows, remplacer `10.0.2.2` par `localhost`. Le CC expose Français/English/Русский quand le flag est actif. Une panne du service ne touche jamais le contrôleur vidéo; l’ancien polling et l’IA locale restent disponibles.

## Tests

```powershell
python -m pytest
python -m ruff check app tests
```

## Docker

```powershell
Copy-Item .env.example .env
docker compose up --build
```

Le conteneur inclut FFmpeg. Pour une exposition publique, placer un reverse proxy TLS devant Uvicorn et ne jamais journaliser les URL HLS privées.

## Test sur PythonAnywhere avec Flask

PythonAnywhere classique utilise WSGI : ce mode fournit donc les routes HTTP
Flask et un polling simulé, sans WebSocket, FFmpeg ou Whisper continu.

```bash
cd ~/chbpconnect/chbp_subtitle_engine
python3.13 -m venv .venv
source .venv/bin/activate
pip install -r requirements-pythonanywhere.txt
```

Dans l'onglet **Web**, créer une application Flask en configuration manuelle,
indiquer le virtualenv, puis remplacer le fichier WSGI par :

```python
import os
import sys

project = "/home/VOTRE_UTILISATEUR/chbpconnect/chbp_subtitle_engine"
if project not in sys.path:
    sys.path.insert(0, project)

os.environ["APP_ENV"] = "production"
os.environ["CHBP_API_TOKEN"] = "REMPLACER_PAR_UN_SECRET_LONG_ET_ALEATOIRE"

from flask_app import application
```

Recharger ensuite l'application dans l'onglet **Web** et tester :

```bash
curl https://VOTRE_UTILISATEUR.pythonanywhere.com/api/v1/health
curl -X POST https://VOTRE_UTILISATEUR.pythonanywhere.com/api/v1/subtitles/start \
  -H 'Content-Type: application/json' \
  -H 'Authorization: Bearer VOTRE_SECRET' \
  -d '{"channel_id":"rtnc","target_languages":["fr","en","ru"]}'
curl 'https://VOTRE_UTILISATEUR.pythonanywhere.com/api/v1/subtitles/poll/rtnc?after=0'
```

Le client Flutter actuel utilise un WebSocket pour recevoir les segments. Pour
tester ce déploiement Flask dans l'application mobile, il faudra lui ajouter un
client de polling HTTP vers `/api/v1/subtitles/poll/<channel_id>`. Le service
FastAPI reste la cible adaptée à la version temps réel complète.
