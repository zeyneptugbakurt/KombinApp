"""Kombin AI servisi (FastAPI).

Çalıştırma (ml/ klasöründen):
    uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

Uç noktalar:
    GET  /health                 -> servis ayakta mı
    POST /analyze-image          -> (test için) dosya yükle, sonucu JSON al. Firebase gerekmez.
    POST /analyze {outfit_id}    -> Firestore'dan kombini oku, analiz et, sonucu kombine yaz.
"""
from __future__ import annotations

import base64
import io
import os
import threading
import time

import requests
from fastapi import BackgroundTasks, FastAPI, File, Header, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from PIL import Image
from pydantic import BaseModel

from .pipeline import OutfitAnalyzer

app = FastAPI(title="Kombin AI", version="0.2.0")
# Geliştirme: Flutter web, localhost'tan ve aynı Wi-Fi'deki telefondan (yerel IP) çağırabilsin diye.
app.add_middleware(CORSMiddleware, allow_origin_regex=r"http://(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+)(:\d+)?",
                   allow_methods=["*"], allow_headers=["*"])
analyzer = OutfitAnalyzer()

# Firebase Admin isteğe bağlı: GOOGLE_APPLICATION_CREDENTIALS ortam değişkeni
# servis hesabı JSON dosyasını göstermeli. Bu dosya ASLA GitHub'a yüklenmemeli.
_db = None
if os.getenv("GOOGLE_APPLICATION_CREDENTIALS"):
    import firebase_admin
    from firebase_admin import auth as fb_auth
    from firebase_admin import firestore

    firebase_admin.initialize_app()
    _db = firestore.client()


class AnalyzeRequest(BaseModel):
    outfit_id: str


@app.get("/health")
def health():
    return {
        "ok": True,
        "firebase": _db is not None,
        "scorer": analyzer.scorer is not None,
        "detector": analyzer.detector.model is not None,
        "catalog": analyzer.catalog.ready,
    }


@app.post("/analyze-image")
async def analyze_image(file: UploadFile = File(...)):
    img = Image.open(io.BytesIO(await file.read()))
    r = analyzer.analyze(img)
    return {**r.to_firestore(), "matches": r.matches}


def _verify(authorization: str | None) -> str:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(401, "Token yok")
    try:
        return fb_auth.verify_id_token(authorization.split(" ", 1)[1])["uid"]
    except Exception as e:  # noqa: BLE001
        raise HTTPException(401, f"Geçersiz token: {e}")


def _run_and_store(outfit_id: str):
    ref = _db.collection("outfits").document(outfit_id)
    snap = ref.get()
    if not snap.exists:
        return
    data = snap.to_dict()
    try:
        # Fotoğraf ücretsiz planda Firestore'da (outfit_images/{id}, base64) tutuluyor.
        img_doc = _db.collection("outfit_images").document(outfit_id).get()
        if img_doc.exists:
            raw = base64.b64decode(img_doc.to_dict()["data"])
        else:  # eski/Storage sürümü
            resp = requests.get(data["imageUrl"], timeout=30)
            resp.raise_for_status()
            raw = resp.content
        result = analyzer.analyze(Image.open(io.BytesIO(raw)))

        # Kullanıcının linkini girmediği kategoriler için AI önerisi ekle
        items = list(data.get("items") or [])
        linked = {it["category"] for it in items if it.get("link")}
        for m in result.matches:
            if m["category"] in linked:
                continue
            items.append({
                "category": m["category"],
                "name": m["name"],
                "storeName": m["store"],
                "link": m["url"],
                "source": "ai",
                "confidence": round(m["similarity"], 3),
            })
            linked.add(m["category"])

        ref.update({
            "ai": {**result.to_firestore(), "analyzedAt": firestore.SERVER_TIMESTAMP},
            "aiStatus": "done",
            "items": items,
        })
    except Exception as e:  # noqa: BLE001
        ref.update({"aiStatus": "error", "aiError": str(e)[:300]})


def _pending_worker(interval: int = 15):
    """Bekleyen kombinleri düzenli tarar. Uygulamanın isteği servise ulaşamadıysa
    (servis kapalıydı, adres yanlıştı) kombin yine de analiz edilir."""
    while True:
        try:
            for snap in _db.collection("outfits").where("aiStatus", "==", "pending").stream():
                _run_and_store(snap.id)
        except Exception as e:  # noqa: BLE001
            print("bekleyen tarama hatası:", e)
        time.sleep(interval)


if _db is not None:
    threading.Thread(target=_pending_worker, daemon=True).start()


@app.post("/analyze", status_code=202)
def analyze(req: AnalyzeRequest, bg: BackgroundTasks,
            authorization: str | None = Header(default=None)):
    if _db is None:
        raise HTTPException(503, "Firebase yapılandırılmadı (GOOGLE_APPLICATION_CREDENTIALS)")
    uid = _verify(authorization)
    snap = _db.collection("outfits").document(req.outfit_id).get()
    if not snap.exists:
        raise HTTPException(404, "Kombin bulunamadı")
    if snap.to_dict().get("ownerId") != uid:
        raise HTTPException(403, "Sadece kendi kombinini analiz ettirebilirsin")
    bg.add_task(_run_and_store, req.outfit_id)
    return {"status": "queued"}
