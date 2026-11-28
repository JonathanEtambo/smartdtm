@echo off
setlocal
cd /d "%~dp0"
if not exist logs mkdir logs
if not exist runtime mkdir runtime
echo CHBP Streaming Server
echo ---------------------
if not exist "mediamtx.exe" (echo ERREUR: copiez mediamtx.exe dans %CD%& exit /b 1)
where cloudflared.exe >nul 2>&1 || (echo ERREUR: cloudflared introuvable& exit /b 1)
tasklist /FI "IMAGENAME eq mediamtx.exe" | find /I "mediamtx.exe" >nul || start "CHBP MediaMTX" /B mediamtx.exe mediamtx.yml ^> logs\mediamtx-console.log 2^>^&1
timeout /t 3 /nobreak >nul
powershell -NoProfile -Command "try{Invoke-WebRequest http://127.0.0.1:8888/ -UseBasicParsing -TimeoutSec 3|Out-Null}catch{if($_.Exception.Response.StatusCode.value__ -ne 404){exit 1}}" || (echo ERREUR: le port HLS 8888 ne repond pas& exit /b 1)
tasklist /FI "IMAGENAME eq cloudflared.exe" | find /I "cloudflared.exe" >nul || start "CHBP Cloudflare" /B cloudflared.exe tunnel --config cloudflare\config.local.yml run chbp-live ^> logs\cloudflared.log 2^>^&1
echo MediaMTX : demarre
echo Cloudflare Tunnel : demarre
echo Flux local : http://127.0.0.1:8888/chbp-tv/index.m3u8
echo Flux public : https://live.fermekilo6.com/chbp-tv/index.m3u8
endlocal
