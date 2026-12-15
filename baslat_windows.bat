@echo off
chcp 65001 >nul
REM Kombin: AI servisini ve uygulamayi baslatir (Windows)
cd /d "%~dp0"
set KEY=
for %%f in ("%USERPROFILE%\Desktop\gizli\*.json") do set KEY=%%f
if defined KEY (echo Firebase anahtari: %KEY%) else (echo UYARI: Firebase anahtari bulunamadi - AI sonuclari uygulamaya yazilmaz. README.md Kurulum 4. adim)
echo == AI servisi ayri pencerede baslatiliyor (http://localhost:8000) ==
start "Kombin AI servisi" cmd /k call "%~dp0ml\servis_windows.bat"
timeout /t 8 >nul
echo == Uygulama baslatiliyor (Chrome, http://localhost:5050) ==
cd mobile
call flutter run -d chrome --web-port 5050
pause
