#!/bin/bash
# Kombin: AI servisini, derin öğrenme demosunu (Gradio) ve uygulamayı başlatır (Mac)
cd "$(dirname "$0")" || exit 1
ROOT="$(pwd)"
KEY=$(ls ~/Desktop/gizli/*.json ~/gizli/*.json 2>/dev/null | head -1)
if [ -n "$KEY" ]; then
  export GOOGLE_APPLICATION_CREDENTIALS="$KEY"
  echo "Firebase anahtarı: $KEY"
else
  echo "UYARI: Firebase anahtarı bulunamadı; AI sonuçları uygulamaya yazılmaz (README.md, Kurulum 4. adım)."
fi
# Eski süreçleri kapat
lsof -tiTCP:8000 -sTCP:LISTEN | xargs kill 2>/dev/null
lsof -tiTCP:5050 -sTCP:LISTEN | xargs kill 2>/dev/null
# Portlar boşalana kadar en fazla 10 saniye bekle
for i in $(seq 1 20); do
  [ -z "$(lsof -tiTCP:8000 -tiTCP:5050 -sTCP:LISTEN)" ] && break
  sleep 0.5
done
echo "== AI servisi başlatılıyor (http://localhost:8000) =="
cd "$ROOT/ml"
source .venv/bin/activate
uvicorn app.main:app --host 0.0.0.0 --port 8000 > "$ROOT/ml/servis.log" 2>&1 &
AI_PID=$!
DEMO_PID=""
trap 'kill $AI_PID $DEMO_PID 2>/dev/null' EXIT
for i in $(seq 1 60); do
  curl -s http://127.0.0.1:8000/health >/dev/null && break
  sleep 1
done
curl -s http://127.0.0.1:8000/health && echo
echo "== Derin öğrenme demosu (http://localhost:7860) =="
if lsof -tiTCP:7860 -sTCP:LISTEN >/dev/null; then
  echo "Demo zaten açık."
  open http://localhost:7860
else
  GRADIO_SERVER_PORT=7860 GRADIO_ANALYTICS_ENABLED=False python demo_gradio.py > "$ROOT/ml/demo.log" 2>&1 &
  DEMO_PID=$!
  # Model yüklenince tarayıcıda açılır; uygulama bu arada başlamaya devam eder.
  ( for i in $(seq 1 90); do
      curl -s http://127.0.0.1:7860 >/dev/null && { open http://localhost:7860; break; }
      sleep 1
    done ) &
fi
echo "== Uygulama başlatılıyor (Chrome, http://localhost:5050) =="
cd "$ROOT/mobile"
flutter run -d chrome --web-port 5050
