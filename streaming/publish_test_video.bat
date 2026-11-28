@echo off
where ffmpeg.exe >nul 2>&1 || (echo FFmpeg introuvable dans PATH& exit /b 1)
if "%~1"=="" (echo Usage: publish_test_video.bat video_test.mp4& exit /b 1)
ffmpeg -re -stream_loop -1 -i "%~1" -c:v libx264 -preset veryfast -b:v 800k -maxrate 800k -bufsize 1600k -r 25 -g 50 -c:a aac -b:a 64k -ar 44100 -f flv rtmp://127.0.0.1/chbp-tv
