@echo off
REM baslat_windows.bat tarafindan acilir: AI servisini calistirir.
cd /d "%~dp0"
call .venv\Scripts\activate.bat
if defined KEY set "GOOGLE_APPLICATION_CREDENTIALS=%KEY%"
REM Derin ogrenme demosu (Gradio): zaten aciksa ikinci kez baslatilmaz.
set GRADIO_SERVER_PORT=7860
set GRADIO_ANALYTICS_ENABLED=False
netstat -ano | findstr /r /c:":7860 .*LISTENING" >nul
if errorlevel 1 start "Kombin derin ogrenme demosu" cmd /k python demo_gradio.py
start "" /min cmd /c "timeout /t 25 >nul & start http://localhost:7860"
uvicorn app.main:app --host 0.0.0.0 --port 8000
