"""Maryland Polyvore verisinden OutfitScorer için puan etiketli CSV üretir.

Polyvore'da "kullanıcı puanı" yok; ama her kombinin beğeni (likes) sayısı var ve
kombinler gerçek kullanıcıların uyumlu bulup oluşturduğu setler. Bunu iki adımda
0-5 arası puana çeviriyoruz:

  * Pozitif (gerçek kombin):  puan = 3.0 + 2.0 * yüzdelik(log(1 + likes))  -> 3.0-5.0
  * Negatif (bozulmuş kombin): her parça, AYNI kategoriden rastgele başka bir
    kombinin parçasıyla değiştirilir                                  -> 1.0
    (Kategori korunduğu için model "kaç parça var" gibi kolay ipuçlarına
    dayanamaz, renk/stil uyumunu öğrenmek zorunda kalır.)

Her kombin için en fazla 4 parçadan 2x2 kolaj (beyaz zemin) oluşturulur ve
image_path,score biçiminde CSV yazılır (training/datasets.py ile uyumlu).

Gerekli dosyalar (bkz. docs/AI_ARASTIRMA.md):
  polyvore/train_no_dup.json, valid_no_dup.json   (github.com/xthan/polyvore-dataset)
  images/<set_id>/<index>.jpg                      (Kaggle: maryland-polyvore-images)

Kullanım (ml/ klasöründen, Colab'da):
    python -m training.prepare_polyvore --json /content/polyvore/train_no_dup.json \
        --images /content/images --out-dir /content/collages/train \
        --csv data/outfit_scores_train.csv --limit 8000
    python -m training.prepare_polyvore --json /content/polyvore/valid_no_dup.json \
        --images /content/images --out-dir /content/collages/val \
        --csv data/outfit_scores_val.csv --limit 1500
"""
from __future__ import annotations

import argparse
import csv
import json
import random
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image

CELL = 224  # her parça 224x224, kolaj 448x448


def item_path(images: Path, set_id: str, index: int) -> Path:
    return images / str(set_id) / f"{index}.jpg"


def collage(paths: list[Path], out: Path) -> bool:
    canvas = Image.new("RGB", (CELL * 2, CELL * 2), "white")
    n = 0
    for p in paths[:4]:
        try:
            im = Image.open(p).convert("RGB")
        except Exception:
            continue
        im.thumbnail((CELL, CELL))
        x, y = (n % 2) * CELL, (n // 2) * CELL
        canvas.paste(im, (x + (CELL - im.width) // 2, y + (CELL - im.height) // 2))
        n += 1
    if n < 2:
        return False
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, quality=90)
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", required=True)
    ap.add_argument("--images", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--csv", required=True)
    ap.add_argument("--limit", type=int, default=0, help="0 = hepsi")
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()

    rng = random.Random(args.seed)
    images, out_dir = Path(args.images), Path(args.out_dir)
    outfits = json.load(open(args.json))
    rng.shuffle(outfits)
    if args.limit:
        outfits = outfits[: args.limit]

    # Kategori -> (set_id, index) havuzu: negatif üretmek için
    pool: dict[int, list[tuple[str, int]]] = defaultdict(list)
    for o in outfits:
        for it in o["items"]:
            pool[it["categoryid"]].append((o["set_id"], it["index"]))

    likes = np.array([o.get("likes", 0) for o in outfits], dtype=float)
    ranks = np.log1p(likes).argsort().argsort() / max(len(likes) - 1, 1)  # 0-1 yüzdelik

    rows = []
    for o, r in zip(outfits, ranks):
        sid, items = o["set_id"], o["items"][:4]
        pos = [item_path(images, sid, it["index"]) for it in items]
        if collage(pos, out_dir / f"{sid}_pos.jpg"):
            rows.append((str(out_dir / f"{sid}_pos.jpg"), round(3.0 + 2.0 * r, 3)))
        neg = []
        for it in items:
            cands = [c for c in pool[it["categoryid"]] if c[0] != sid]
            s2, i2 = rng.choice(cands) if cands else (sid, it["index"])
            neg.append(item_path(images, s2, i2))
        if collage(neg, out_dir / f"{sid}_neg.jpg"):
            rows.append((str(out_dir / f"{sid}_neg.jpg"), 1.0))

    Path(args.csv).parent.mkdir(parents=True, exist_ok=True)
    with open(args.csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["image_path", "score"])
        w.writerows(rows)
    print(f"{len(rows)} satır yazıldı -> {args.csv}")


if __name__ == "__main__":
    main()
