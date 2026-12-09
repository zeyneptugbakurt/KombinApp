"""Sunum için veri analizi grafikleri ve deney özet tablosu üretir.

    python -m training.report --data data --results results --polyvore /content/polyvore

Çıktılar results/figures/: puan_dagilimi.png, desen_dagilimi.png, deney_karsilastirma.png
ve results/summary.csv (+ summary.md, sunuma kopyalanacak tablo).
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402

from models.patterns import PATTERNS  # noqa: E402

NAMES = {
    "d1_rules": "D1 Kural tabanlı (eğitimsiz)",
    "d2_frozen": "D2 EffNet-B0 donuk omurga",
    "d3_finetune": "D3 EffNet-B0 ince ayar (sadece görsel)",
    "d4_finetune_aux": "D4 EffNet-B0 ince ayar + renk/trend/desen",
}


def data_figures(data: Path, figs: Path, polyvore: Path | None):
    rows = []
    for split in ("train", "val", "test"):
        p = data / f"outfit_scores_{split}.csv"
        if p.exists():
            df = pd.read_csv(p)
            rows.append({"küme": split, "görsel": len(df), "gerçek(1)": int(df.label.sum()),
                         "bozuk(0)": int((df.label == 0).sum())})
    if rows:
        fig, ax = plt.subplots(figsize=(6, 3.6))
        df = pd.read_csv(data / "outfit_scores_train.csv")
        ax.hist(df[df.label == 1].score, bins=20, alpha=0.8, label="gerçek kombin (3-5)")
        ax.hist(df[df.label == 0].score, bins=5, alpha=0.8, label="bozulmuş kombin (1)")
        ax.set_xlabel("hedef puan")
        ax.set_ylabel("örnek sayısı")
        ax.set_title("Eğitim kümesi puan dağılımı")
        ax.legend()
        fig.tight_layout()
        fig.savefig(figs / "puan_dagilimi.png", dpi=150)
        plt.close(fig)

    counts = {}
    for split in ("train", "val", "test"):
        p = data / f"patterns_{split}.csv"
        if p.exists():
            counts[split] = pd.read_csv(p).pattern.value_counts().reindex(PATTERNS).fillna(0)
    if counts:
        fig, ax = plt.subplots(figsize=(7, 3.6))
        x = np.arange(len(PATTERNS))
        w = 0.8 / len(counts)
        for i, (k, v) in enumerate(counts.items()):
            ax.bar(x + i * w, v.values, w, label=k)
        ax.set_xticks(x + w * (len(counts) - 1) / 2, PATTERNS, rotation=30)
        ax.set_title("Desen sınıf dağılımı")
        ax.legend()
        fig.tight_layout()
        fig.savefig(figs / "desen_dagilimi.png", dpi=150)
        plt.close(fig)

    stats = {"outfit_splits": rows, "pattern_counts": {k: v.astype(int).to_dict()
                                                       for k, v in counts.items()}}
    if polyvore and (polyvore / "train_no_dup.json").exists():
        for split in ("train", "valid", "test"):
            d = json.load(open(polyvore / f"{split}_no_dup.json"))
            stats[f"polyvore_{split}"] = {
                "kombin": len(d), "parça": sum(len(o["items"]) for o in d),
                "likes_medyan": float(np.median([o["likes"] for o in d]))}
    (figs / "data_stats.json").write_text(json.dumps(stats, indent=2, ensure_ascii=False))
    print(json.dumps(stats, indent=2, ensure_ascii=False))


def summary(results: Path, figs: Path):
    rows = []
    for name, label in NAMES.items():
        p = results / name / "metrics.json"
        if not p.exists():
            continue
        m = json.loads(p.read_text())
        t, c = m.get("test", {}), m.get("compat", {})
        rows.append({"deney": label, "test MAE": t.get("mae"), "test Spearman": t.get("spearman"),
                     "test Acc": t.get("acc"), "test F1": t.get("f1"), "test AUC": t.get("auc"),
                     "Han uyumluluk AUC": c.get("auc"), "parametre": m.get("params")})
    if not rows:
        return
    df = pd.DataFrame(rows)
    df.to_csv(results / "summary.csv", index=False)
    r = df.round(3).fillna("-").astype(str)
    md = ["| " + " | ".join(r.columns) + " |", "|" + "---|" * len(r.columns)]
    md += ["| " + " | ".join(row) + " |" for row in r.values]
    (results / "summary.md").write_text("\n".join(md) + "\n")
    print(df.round(3).to_string(index=False))

    fig, ax = plt.subplots(figsize=(8, 3.8))
    x = np.arange(len(df))
    for i, k in enumerate(["test AUC", "test F1", "Han uyumluluk AUC"]):
        ax.bar(x + i * 0.27, df[k].fillna(0), 0.27, label=k)
    ax.set_xticks(x + 0.27, [d.split(" ")[0] for d in df.deney])
    ax.set_ylim(0, 1)
    ax.axhline(0.5, color="gray", ls="--", lw=0.8)
    ax.set_title("Deney karşılaştırması")
    ax.legend(loc="lower right")
    fig.tight_layout()
    fig.savefig(figs / "deney_karsilastirma.png", dpi=150)
    plt.close(fig)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--data", default="data")
    ap.add_argument("--results", default="results")
    ap.add_argument("--polyvore", default="")
    a = ap.parse_args()
    results = Path(a.results)
    figs = results / "figures"
    figs.mkdir(parents=True, exist_ok=True)
    data_figures(Path(a.data), figs, Path(a.polyvore) if a.polyvore else None)
    summary(results, figs)


if __name__ == "__main__":
    main()
