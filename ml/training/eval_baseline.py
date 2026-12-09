"""Deney 1: eğitimsiz kural tabanlı taban çizgisi (renk teorisi + trend + desen kuralı).

Derin öğrenme modelinin gerçekten bir şey öğrendiğini göstermek için aynı test
kümelerinde bu formülün metriklerini hesaplar.

    python -m training.eval_baseline --csv data/outfit_scores_val.csv \
        data/outfit_scores_test.csv data/compat_test.csv --name d1_rules
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np

from models.features import rule_score
from training.datasets import OutfitScoreDataset
from training.metrics import save_json, score_metrics


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--csv", nargs="+", required=True)
    ap.add_argument("--name", default="d1_rules")
    ap.add_argument("--results", default="results")
    args = ap.parse_args()

    res = Path(args.results) / args.name
    res.mkdir(parents=True, exist_ok=True)
    final = {"name": args.name, "params": 0}
    for csv in args.csv:
        ds = OutfitScoreDataset(csv, transform=None)
        preds = [rule_score(ds.features(i)) for i in range(len(ds))]
        m = score_metrics(preds, ds.df.score, ds.df.label)
        split = Path(csv).stem.replace("outfit_scores_", "").replace("_test", "")
        final[split] = m
        df = ds.df.copy()
        df["pred"] = np.round(preds, 3)
        df["abs_err"] = (df.pred - df.score).abs()
        df.sort_values("abs_err", ascending=False).to_csv(res / f"{split}_preds.csv", index=False)
        print(split, {k: round(v, 4) for k, v in m.items()})
    save_json(final, res / "metrics.json")


if __name__ == "__main__":
    main()
