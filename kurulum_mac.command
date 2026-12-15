#!/bin/bash
# Kombin: tek seferlik kurulum (Mac)
cd "$(dirname "$0")" || exit 1
set -e
echo "== 1/3 Python ortamı kuruluyor (ml/.venv) =="
cd ml
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
pip install -r requirements.txt
deactivate
cd ..
echo "== 2/3 Flutter paketleri indiriliyor =="
cd mobile
flutter pub get
cd ..
echo "== 3/3 Kontrol =="
if ls ml/weights/*.pt >/dev/null 2>&1; then echo "Model ağırlıkları: tamam"; else echo "UYARI: ml/weights/ içinde .pt dosyası yok (README.md, Kurulum 3. adım)"; fi
if ls ~/Desktop/gizli/*.json ~/gizli/*.json 2>/dev/null | grep -q .; then echo "Firebase anahtarı: bulundu"; else echo "UYARI: Firebase anahtarı yok (README.md, Kurulum 4. adım)"; fi
echo
echo "Kurulum bitti. Çalıştırmak için baslat_mac.command dosyasını açın."
read -n 1 -s -r -p "Kapatmak için bir tuşa basın..."
