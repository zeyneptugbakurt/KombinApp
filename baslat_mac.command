#!/bin/bash
# Kombin: AI servisini ve uygulamayı başlatır (Mac)
cd "$(dirname "$0")" || exit 1
ROOT="$(pwd)"
KEY=$(ls ~/Desktop/gizli/*.json ~/gizli/*.json 2>/dev/null | head -1)
if [ -n "$KEY" ]; then
  export GOOGLE_APPLICATION_CREDENTIALS="$KEY"
  echo "Firebase anahtarı: $KEY"
else
  echo "UYARI: Firebase anahtarı bulunamadı; AI sonuçları uygulamaya yazılmaz (KURULUM.md 3. adım)."
fi
# Eski süreçleri kapat
lsof -ti :8000 | xargs kill 2>/dev/null
lsof -ti :5050 | xargs kill 2>/dev/null
echo "== AI servisi başlatılıyor (http://localhost:8000) =="
cd "$ROOT/ml"
source .venv/bin/activate
uvicorn app.main:app --host 127.0.0.1 --port 8000 > "$ROOT/ml/servis.log" 2>&1 &
AI_PID=$!
trap 'kill $AI_PID 2>/dev/null' EXIT
for i in $(seq 1 60); do
  curl -s http://127.0.0.1:8000/health >/dev/null && break
  sleep 1
done
curl -s http://127.0.0.1:8000/health && echo
echo "== Uygulama başlatılıyor (Chrome, http://localhost:5050) =="
cd "$ROOT/mobile"
flutter run -d chrome --web-port 5050
