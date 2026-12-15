@echo off
chcp 65001 >nul
REM Kombin: tek seferlik kurulum (Windows)
cd /d "%~dp0"
echo == 1/3 Python ortami kuruluyor (ml\.venv) ==
cd ml
python -m venv .venv || goto :hata
call .venv\Scripts\activate.bat
python -m pip install --upgrade pip
pip install -r requirements.txt || goto :hata
call deactivate
cd ..
echo == 2/3 Flutter paketleri indiriliyor ==
cd mobile
call flutter pub get || goto :hata
cd ..
echo == 3/3 Kontrol ==
if exist ml\weights\outfit_scorer.pt (echo Model agirliklari: tamam) else (echo UYARI: ml\weights icinde model yok - README.md Kurulum 3. adim)
if exist "%USERPROFILE%\Desktop\gizli\*.json" (echo Firebase anahtari: bulundu) else (echo UYARI: Firebase anahtari yok - README.md Kurulum 4. adim)
echo.
echo Kurulum bitti. Calistirmak icin baslat_windows.bat dosyasini acin.
pause
exit /b 0
:hata
echo HATA: kurulum yarida kaldi. Mesaji okuyun, README.md dosyasina bakin.
pause
exit /b 1
