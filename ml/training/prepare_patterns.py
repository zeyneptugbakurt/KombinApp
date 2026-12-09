"""Polyvore ürün adlarından desen sınıflandırma veri seti (zayıf etiket) üretir.

Her ürün görseli (images/<set_id>/<index>.jpg) adındaki anahtar kelimeye göre
7 desen sınıfından birine atanır (models/patterns.py). "duz" sınıfı az örnekli
olduğu için, adında hiç desen/baskı kelimesi olmayan giysilerden ek "düz adayı"
örnekler eklenir (en fazla --plain-extra kadar). Train/val/test ayrımı Polyvore'un
kendi kombin ayrımından gelir; böylece aynı ürün iki kümeye düşmez.

Kullanım (ml/ klasöründen):
    python -m training.prepare_patterns --json /content/polyvore/train_no_dup.json \
        --images /content/images --csv data/patterns_train.csv --plain-extra 1500
"""
from __future__ import annotations

import argparse
import csv
import json
import random
from collections import Counter
from pathlib import Path

from models.patterns import WEARABLE_CATS, is_plain_candidate, label_from_name


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", required=True)
    ap.add_argument("--images", required=True)
    ap.add_argument("--csv", required=True)
    ap.add_argument("--plain-extra", type=int, default=1500,
                    help="anahtar kelimesiz 'düz adayı' örnek sayısı üst sınırı")
    ap.add_argument("--seed", type=int, default=42)
    args = ap.parse_args()

    rng = random.Random(args.seed)
    images = Path(args.images)
    rows, plain = [], []
    seen = set()
    for o in json.load(open(args.json)):
        for it in o["items"]:
            if it["categoryid"] not in WEARABLE_CATS:
                continue
            p = images / str(o["set_id"]) / f"{it['index']}.jpg"
            key = it["name"].lower().strip()
            if key in seen or not p.exists():
                continue
            seen.add(key)
            lab = label_from_name(it["name"])
            if lab:
                rows.append((str(p), lab))
            elif is_plain_candidate(it["name"]):
                plain.append((str(p), "duz"))

    rng.shuffle(plain)
    rows += plain[: args.plain_extra]
    rng.shuffle(rows)

    Path(args.csv).parent.mkdir(parents=True, exist_ok=True)
    with open(args.csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["image_path", "pattern"])
        w.writerows(rows)
    print(f"{len(rows)} satır -> {args.csv}")
    for k, v in Counter(r[1] for r in rows).most_common():
        print(f"  {k:15s} {v}")


if __name__ == "__main__":
    main()
