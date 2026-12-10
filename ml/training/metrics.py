"""Ortak metrikler ve grafikler (sunumdaki 7-8. slaytlar buradan beslenir)."""
from __future__ import annotations

import json
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy.stats import spearmanr  # noqa: E402
from sklearn.metrics import (accuracy_score, confusion_matrix, f1_score,  # noqa: E402
                             roc_auc_score)

THRESHOLD = 2.0  # puan > 2.0 ise "uyumlu" tahmini (hedefler: uyumsuz 1.0, uyumlu 3-5)


def score_metrics(pred, target, label) -> dict:
    """Regresyon (MAE, Spearman) + ikili uyumluluk (Accuracy, F1, AUC) metrikleri."""
    pred, target, label = map(np.asarray, (pred, target, label))
    out = {"mae": float(np.abs(pred - target).mean())}
    out["spearman"] = float(spearmanr(pred, target).correlation)
    pos = label == 1
    if pos.sum() > 2:
        out["spearman_pos"] = float(spearmanr(pred[pos], target[pos]).correlation)
    if len(set(label.tolist())) == 2:
        yhat = (pred > THRESHOLD).astype(int)
        out["auc"] = float(roc_auc_score(label, pred))
        out["acc"] = float(accuracy_score(label, yhat))
        out["f1"] = float(f1_score(label, yhat))
    return out


def class_metrics(pred, target, names) -> dict:
    return {"acc": float(accuracy_score(target, pred)),
            "macro_f1": float(f1_score(target, pred, average="macro")),
            "per_class_f1": dict(zip(names, f1_score(target, pred, average=None,
                                                     labels=range(len(names))).tolist()))}


def plot_history(history: list[dict], keys: list[str], out: Path, title: str):
    """history: her epoch için {"train_loss":..., "val_loss":..., ...}."""
    fig, axes = plt.subplots(1, len(keys), figsize=(5 * len(keys), 3.6))
    axes = np.atleast_1d(axes)
    ep = range(1, len(history) + 1)
    for ax, k in zip(axes, keys):
        for split in ("train", "val"):
            name = f"{split}_{k}"
            if name in history[0]:
                ax.plot(ep, [h[name] for h in history], marker="o", label=split)
        ax.set_xlabel("epoch")
        ax.set_title(k)
        ax.grid(alpha=0.3)
        ax.legend()
    fig.suptitle(title)
    fig.tight_layout()
    fig.savefig(out, dpi=150)
    plt.close(fig)


def plot_confusion(pred, target, names, out: Path, title: str):
    cm = confusion_matrix(target, pred, labels=range(len(names)), normalize="true")
    fig, ax = plt.subplots(figsize=(6.5, 5.5))
    im = ax.imshow(cm, cmap="Blues", vmin=0, vmax=1)
    ax.set_xticks(range(len(names)), names, rotation=45, ha="right")
    ax.set_yticks(range(len(names)), names)
    for i in range(len(names)):
        for j in range(len(names)):
            ax.text(j, i, f"{cm[i, j]:.2f}", ha="center", va="center",
                    color="white" if cm[i, j] > 0.5 else "black", fontsize=8)
    ax.set_xlabel("tahmin")
    ax.set_ylabel("gerçek")
    ax.set_title(title)
    fig.colorbar(im)
    fig.tight_layout()
    fig.savefig(out, dpi=150)
    plt.close(fig)


def save_json(obj, out: Path):
    out.parent.mkdir(parents=True, exist_ok=True)
    def clean(o):  # NaN geçerli JSON değil; null yaz
        if isinstance(o, float) and o != o:
            return None
        if isinstance(o, dict):
            return {k: clean(v) for k, v in o.items()}
        if isinstance(o, list):
            return [clean(v) for v in o]
        return o
    out.write_text(json.dumps(clean(obj), indent=2, ensure_ascii=False))
