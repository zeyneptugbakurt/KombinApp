"""Maryland Polyvore verisinden OutfitScorer için puan etiketli CSV üretir.

Polyvore'da "kullanıcı puanı" yok; ama her kombinin beğeni (likes) sayısı var ve
kombinler gerçek kullanıcıların uyumlu bulup oluşturduğu setler. Bunu 1-5 puana
çeviriyoruz:

  * Pozitif (gerçek kombin):  puan = 3.0 + 2.0 * yüzdelik(log(1 + likes))  -> 3.0-5.0
  * Negatif (bozulmuş kombin): her parça, AYNI kategoriden rastgele başka bir
    kombinin parçasıyla değiştirilir                                  -> 1.0
    (Kategori korunduğu için model "kaç parça var" gibi kolay ipuçlarına
    dayanamaz, renk/stil uyumunu öğrenmek zorunda kalır.)

Her kombin için en fazla 4 parçadan 2x2 kolaj (beyaz zemin) oluşturulur ve
image_path,score,label,patterns biçiminde CSV yazılır. `patterns` sütunu
parçaların ürün adlarından çıkarılan desenlerdir (models/patterns.py).

İki mod:
  --json  : train/valid/test_no_dup.json -> regresyon CSV'si (pozitif + negatif)
  --compat: fashion_compatibility_prediction.txt (Han vd. 2017 uyumluluk testi,
            3.076 uyumlu + 4.000 uyumsuz kombin) -> literatürle karşılaştırılabilir
            AUC için CSV. Parça adları için --json test_no_dup.json da verilmeli.

Gerekli dosyalar (bkz. docs/AI_ARASTIRMA.md):
  polyvore/{train,valid,test}_no_dup.json, fashion_compatibility_prediction.txt
      (github.com/xthan/polyvore-dataset -> polyvore.tar.gz)
  images/<set_id>/<index>.jpg   (Hugging Face: Marqo/polyvore, Apache-2.0; item_ID = <set_id>_<index>)

Kullanım (ml/ klasöründen, Colab'da): bkz. notebooks/kombin_colab.ipynb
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

from models.patterns import label_from_name

CELL = 224  # her parça 224x224, kolaj 448x448
MAX_ITEMS = 4


def item_path(images: Path, set_id: str, index: int) -> Path:
    return images / str(set_id) / f"{index}.jpg"


def collage(paths: list[Path], out: Path) -> bool:
    if out.exists():
        return True
    canvas = Image.new("RGB", (CELL * 2, CELL * 2), "white")
    n = 0
    for p in paths:
        if n == MAX_ITEMS:
            break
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


def pats(names: list[str]) -> str:
    return ";".join(p for p in (label_from_name(n) for n in names) if p)


def from_outfits(args, rng) -> list[tuple]:
    images, out_dir = Path(args.images), Path(args.out_dir)
    outfits = json.load(open(args.json))
    # Sadece görseli olan parçaları tut (bazı görsel kopyalarında parçaların bir kısmı
    # eksik). Böylece pozitif ve negatif kolajlar aynı sayıda parça içerir; model
    # "az parçalı = uyumsuz" gibi bir kısayol öğrenemez.
    for o in outfits:
        o["items"] = [it for it in o["items"] if item_path(images, o["set_id"], it["index"]).exists()]
    outfits = [o for o in outfits if len(o["items"]) >= 2]
    rng.shuffle(outfits)
    if args.limit:
        outfits = outfits[: args.limit]

    # Kategori -> (set_id, index, ad) havuzu: negatif üretmek için
    pool: dict[int, list[tuple[str, int, str]]] = defaultdict(list)
    for o in outfits:
        for it in o["items"]:
            pool[it["categoryid"]].append((o["set_id"], it["index"], it["name"]))

    likes = np.array([o.get("likes", 0) for o in outfits], dtype=float)
    ranks = np.log1p(likes).argsort().argsort() / max(len(likes) - 1, 1)  # 0-1 yüzdelik

    rows = []
    for k, (o, r) in enumerate(zip(outfits, ranks)):
        sid, items = o["set_id"], o["items"][:MAX_ITEMS]
        pos = [item_path(images, sid, it["index"]) for it in items]
        if collage(pos, out_dir / f"{sid}_pos.jpg"):
            rows.append((str(out_dir / f"{sid}_pos.jpg"), round(3.0 + 2.0 * r, 3), 1,
                         pats([it["name"] for it in items])))
        neg, neg_names = [], []
        for it in items:
            s2, i2, n2 = sid, it["index"], it["name"]
            for _ in range(20):  # aynı kategoriden, başka kombinden bir parça
                c = rng.choice(pool[it["categoryid"]])
                if c[0] != sid:
                    s2, i2, n2 = c
                    break
            neg.append(item_path(images, s2, i2))
            neg_names.append(n2)
        if collage(neg, out_dir / f"{sid}_neg.jpg"):
            rows.append((str(out_dir / f"{sid}_neg.jpg"), 1.0, 0, pats(neg_names)))
        if k % 1000 == 0:
            print(f"  {k}/{len(outfits)} kombin")
    return rows


def from_compat(args) -> list[tuple]:
    images, out_dir = Path(args.images), Path(args.out_dir)
    names = {}
    for o in json.load(open(args.json)):
        for it in o["items"]:
            names[f"{o['set_id']}_{it['index']}"] = it["name"]
    rows = []
    for k, line in enumerate(open(args.compat)):
        parts = line.split()
        if len(parts) < 3:
            continue
        lab, items = int(parts[0]), parts[1:MAX_ITEMS + 1]
        paths = [item_path(images, *it.split("_")) for it in items]
        out = out_dir / f"compat_{k:05d}.jpg"
        if collage(paths, out):
            rows.append((str(out), 4.0 if lab else 1.0, lab,
                         pats([names.get(it, "") for it in items])))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", required=True)
    ap.add_argument("--images", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--csv", required=True)
    ap.add_argument("--compat", default="", help="fashion_compatibility_prediction.txt")
    ap.add_argument("--limit", type=int, default=0, help="0 = hepsi")
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()

    rng = random.Random(args.seed)
    rows = from_compat(args) if args.compat else from_outfits(args, rng)

    Path(args.csv).parent.mkdir(parents=True, exist_ok=True)
    with open(args.csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["image_path", "score", "label", "patterns"])
        w.writerows(rows)
    print(f"{len(rows)} satır yazıldı -> {args.csv}")


if __name__ == "__main__":
    main()
