"""Uygulamadaki gerçek kombin fotoğraflarını ve kullanıcı puanlarını test kümesi olarak dışa aktarır.

Alan farkını (Polyvore ürün kolajı ↔ insan üzerinde gerçek fotoğraf) ölçmek için:
uygulamada en az --min-ratings kişinin puanladığı kombinler, ortalama kullanıcı puanı
hedef alınarak CSV'ye yazılır. Fotoğraflar repo dışına (varsayılan data/app_photos/,
.gitignore'da) kaydedilir; kişisel fotoğraf olduğu için GitHub'a yüklenmez.

    export GOOGLE_APPLICATION_CREDENTIALS=~/Desktop/gizli/<anahtar>.json
    python -m training.export_app_ratings --out data/app_real.csv --min-ratings 2
    python -m training.evaluate --csv data/app_real.csv --weights weights/outfit_scorer.pt
"""
from __future__ import annotations

import argparse
import base64
import csv
import io
from pathlib import Path

from PIL import Image


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="data/app_real.csv")
    ap.add_argument("--photos", default="data/app_photos")
    ap.add_argument("--min-ratings", type=int, default=2)
    args = ap.parse_args()

    import firebase_admin
    from firebase_admin import firestore
    firebase_admin.initialize_app()
    db = firestore.client()

    photos = Path(args.photos)
    photos.mkdir(parents=True, exist_ok=True)
    rows = []
    for snap in db.collection("outfits").stream():
        d = snap.to_dict()
        n = int(d.get("ratingCount") or 0)
        if n < args.min_ratings:
            continue
        img_doc = db.collection("outfit_images").document(snap.id).get()
        if not img_doc.exists:
            continue
        img = Image.open(io.BytesIO(base64.b64decode(img_doc.to_dict()["data"]))).convert("RGB")
        p = photos / f"{snap.id}.jpg"
        img.save(p, quality=92)
        score = float(d["ratingSum"]) / n
        rows.append((str(p), round(min(max(score, 1.0), 5.0), 3), int(score >= 2.5), "", n))

    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["image_path", "score", "label", "patterns", "n_ratings"])
        w.writerows(rows)
    print(f"{len(rows)} kombin -> {args.out}")


if __name__ == "__main__":
    main()
