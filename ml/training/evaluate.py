"""Herhangi bir CSV'de (image_path,score[,label]) uçtan uca analiz hattını değerlendirir.

Gerçek fotoğraflar için tasarlandı: servis ile AYNI yol kullanılır (kişi segmentasyonu,
desen modeli, renk/trend özellikleri, CNN puanı). Ağırlık yoksa kural tabanlı puan
ölçülür, böylece "eğitim öncesi / sonrası" karşılaştırması yapılabilir.

    python -m training.evaluate --csv data/app_real.csv --name gercek_foto
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import pandas as pd
from PIL import Image

from app.pipeline import OutfitAnalyzer
from training.metrics import save_json, score_metrics


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv", required=True)
    ap.add_argument("--name", default="gercek_foto")
    ap.add_argument("--results", default="results")
    a = ap.parse_args()

    df = pd.read_csv(a.csv)
    if "label" not in df:
        df["label"] = (df.score >= 2.5).astype(int)
    an = OutfitAnalyzer()
    preds, notes = [], []
    for p in df.image_path:
        r = an.analyze(Image.open(p))
        preds.append(r.score)
        notes.append(" | ".join(r.notes))
    m = score_metrics(preds, df.score, df.label)
    m.update({"n": len(df), "model": "cnn" if an.scorer is not None else "kural"})
    res = Path(a.results) / a.name
    res.mkdir(parents=True, exist_ok=True)
    df["pred"] = np.round(preds, 3)
    df["abs_err"] = (df.pred - df.score).abs()
    df["notes"] = notes
    df.sort_values("abs_err", ascending=False).to_csv(res / "preds.csv", index=False)
    save_json(m, res / "metrics.json")
    print({k: (round(v, 4) if isinstance(v, float) else v) for k, v in m.items()})


if __name__ == "__main__":
    main()
