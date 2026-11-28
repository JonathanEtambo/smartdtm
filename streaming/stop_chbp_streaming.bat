@echo off
echo Arret des services CHBP...
taskkill /IM mediamtx.exe /T >nul 2>&1
taskkill /IM cloudflared.exe /T >nul 2>&1
echo Services arretes. Les journaux restent disponibles dans streaming\logs.
