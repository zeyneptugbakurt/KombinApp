@echo off
REM baslat_windows.bat tarafindan acilir: AI servisini calistirir.
cd /d "%~dp0"
call .venv\Scripts\activate.bat
if defined KEY set "GOOGLE_APPLICATION_CREDENTIALS=%KEY%"
uvicorn app.main:app --host 127.0.0.1 --port 8000
