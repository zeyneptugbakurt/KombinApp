"""PatternClassifier eğitimi: tek kıyafet görseli -> 7 desen sınıfı.

    python -m training.train_pattern --train data/patterns_train.csv \
        --val data/patterns_val.csv --test data/patterns_test.csv

Sınıflar dengesiz olduğu için çapraz entropi sınıf ağırlıklı (ters frekans) ve
etiket yumuşatmalı (0.1; zayıf/gürültülü etiketlere karşı). İki aşamalı transfer
öğrenme scorer ile aynı. Metrikler: Accuracy, macro-F1, sınıf başına F1,
karışıklık matrisi. Çıktılar results/<name>/.
"""
from __future__ import annotations

import argparse
import time
from pathlib import Path

import torch
import torch.nn as nn
from torch.utils.data import DataLoader

from models.networks import PatternClassifier, eval_tf, train_tf
from models.patterns import PATTERNS
from training.datasets import PatternDataset
from training.metrics import class_metrics, plot_confusion, plot_history, save_json
from training.train_scorer import seed_all


def run_epoch(model, dl, loss_fn, device, optimizer=None):
    train = optimizer is not None
    model.train(train)
    preds, targets, total = [], [], 0.0
    for x, y in dl:
        x, y = x.to(device), y.to(device)
        with torch.set_grad_enabled(train):
            out = model(x)
            loss = loss_fn(out, y)
            if train:
                optimizer.zero_grad()
                loss.backward()
                optimizer.step()
        total += loss.item() * len(y)
        preds += out.argmax(1).cpu().tolist()
        targets += y.cpu().tolist()
    m = class_metrics(preds, targets, PATTERNS)
    m["loss"] = total / len(targets)
    return m, preds, targets


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="pattern_effb0")
    ap.add_argument("--train", required=True)
    ap.add_argument("--val", required=True)
    ap.add_argument("--test", default="")
    ap.add_argument("--epochs", type=int, default=10)
    ap.add_argument("--freeze-epochs", type=int, default=2)
    ap.add_argument("--bs", type=int, default=64)
    ap.add_argument("--patience", type=int, default=3)
    ap.add_argument("--workers", type=int, default=2)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--results", default="results")
    ap.add_argument("--out", default="weights/pattern_classifier.pt")
    args = ap.parse_args()

    seed_all(args.seed)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    res = Path(args.results) / args.name
    res.mkdir(parents=True, exist_ok=True)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)

    def dl(csv, tf, shuffle):
        return DataLoader(PatternDataset(csv, tf), batch_size=args.bs, shuffle=shuffle,
                          num_workers=args.workers)

    tr, va = dl(args.train, train_tf, True), dl(args.val, eval_tf, False)
    counts = tr.dataset.df.pattern.value_counts().reindex(PATTERNS).fillna(1).values
    weights = torch.tensor(counts.sum() / (len(counts) * counts), dtype=torch.float32)
    loss_fn = nn.CrossEntropyLoss(weight=weights.to(device), label_smoothing=0.1)

    model = PatternClassifier(pretrained=True).to(device)
    history, best, bad, opt = [], -1.0, 0, None
    for epoch in range(args.epochs):
        if epoch == 0:
            model.freeze_backbone(True)
            opt = torch.optim.AdamW(model.fc.parameters(), lr=1e-3, weight_decay=1e-4)
        elif epoch == args.freeze_epochs:
            model.freeze_backbone(False)
            opt = torch.optim.AdamW(model.parameters(), lr=1e-4, weight_decay=1e-4)
        t0 = time.time()
        trm, _, _ = run_epoch(model, tr, loss_fn, device, opt)
        vam, _, _ = run_epoch(model, va, loss_fn, device)
        history.append({"epoch": epoch + 1,
                        **{f"train_{k}": v for k, v in trm.items() if k != "per_class_f1"},
                        **{f"val_{k}": v for k, v in vam.items() if k != "per_class_f1"}})
        print(f"epoch {epoch+1:02d} ({time.time()-t0:.0f}s) | train loss {trm['loss']:.3f} "
              f"acc {trm['acc']:.3f} | val loss {vam['loss']:.3f} acc {vam['acc']:.3f} "
              f"macroF1 {vam['macro_f1']:.3f}")
        if vam["macro_f1"] > best:
            best, bad = vam["macro_f1"], 0
            torch.save(model.state_dict(), args.out)
            print(f"  -> en iyi model kaydedildi ({args.out})")
        else:
            bad += 1
            if bad >= args.patience:
                print("  erken durdurma")
                break

    save_json(history, res / "history.json")
    plot_history(history, ["loss", "acc", "macro_f1"], res / "loss.png", args.name)

    model.load_state_dict(torch.load(args.out, map_location=device))
    final = {"name": args.name, "class_counts_train": dict(zip(PATTERNS, counts.tolist()))}
    for split, csv in (("val", args.val), ("test", args.test)):
        if not csv:
            continue
        m, p, t = run_epoch(model, va if split == "val" else dl(csv, eval_tf, False),
                            loss_fn, device)
        final[split] = m
        plot_confusion(p, t, PATTERNS, res / f"confusion_{split}.png",
                       f"Desen karışıklık matrisi ({split})")
        print(split, f"acc {m['acc']:.3f} macroF1 {m['macro_f1']:.3f}")
    save_json(final, res / "metrics.json")


if __name__ == "__main__":
    main()
