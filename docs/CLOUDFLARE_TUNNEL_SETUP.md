# Cloudflare Named Tunnel

Le domaine fixe de test est `live.fermekilo6.com`. Aucune URL `trycloudflare.com` ne doit être utilisée.

```powershell
winget install --id Cloudflare.cloudflared
cloudflared tunnel login
cloudflared tunnel create chbp-live
cloudflared tunnel route dns chbp-live live.fermekilo6.com
Copy-Item streaming\cloudflare\config.example.yml streaming\cloudflare\config.local.yml
cloudflared tunnel --config streaming\cloudflare\config.local.yml run chbp-live
```

Remplacer `USERNAME` et `TUNNEL_ID` dans le fichier local avec les valeurs fournies par Cloudflare. Ne jamais versionner le JSON de credentials ni `config.local.yml`. Pour un service Windows, ouvrir PowerShell en administrateur puis exécuter `cloudflared service install`; vérifier ensuite `https://live.fermekilo6.com/chbp-tv/index.m3u8` depuis un autre réseau.
