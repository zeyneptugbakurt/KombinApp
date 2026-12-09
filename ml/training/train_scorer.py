"""OutfitScorer eğitimi (CNN + renk/trend özellik birleşimi, regresyon).

Kullanım (ml/ klasöründen):
    python -m training.train_scorer --train data/outfit_scores_train.csv \
        --val data/outfit_scores_val.csv --epochs 15

İki aşamalı transfer öğrenme:
  1) İlk `--freeze-epochs` boyunca omurga donuk, sadece baş (head) eğitilir.
  2) Sonra tüm ağ düşük öğrenme oranıyla ince ayarlanır (fine-tuning).
Metrikler: MAE (ortalama mutlak hata, yıldız cinsinden) ve Spearman sıra korelasyonu.
"""
from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
import torch
import torch.nn as nn
from scipy.stats import spearmanr
from torch.utils.data import DataLoader

from models.networks import OutfitScorer, eval_tf, train_tf
from training.datasets import OutfitScoreDataset


def run_epoch(model, loader, loss_fn, device, optimizer=None):
    train = optimizer is not None
    model.train(train)
    preds, targets, total = [], [], 0.0
    for img, aux, y in loader:
        img, aux, y = img.to(device), aux.to(device), y.to(device)
        with torch.set_grad_enabled(train):
            out = model(img, aux)
            loss = loss_fn(out, y)
            if train:
                optimizer.zero_grad()
                loss.backward()
                optimizer.step()
        total += loss.item() * len(y)
        preds += out.detach().cpu().tolist()
        targets += y.cpu().tolist()
    preds, targets = np.array(preds), np.array(targets)
    return (total / len(targets),
            float(np.abs(preds - targets).mean()),
            float(spearmanr(preds, targets).correlation))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--train", required=True)
    ap.add_argument("--val", required=True)
    ap.add_argument("--epochs", type=int, default=15)
    ap.add_argument("--freeze-epochs", type=int, default=3)
    ap.add_argument("--bs", type=int, default=32)
    ap.add_argument("--out", default="weights/outfit_scorer.pt")
    args = ap.parse_args()

    device = "cuda" if torch.cuda.is_available() else "cpu"
    tr = DataLoader(OutfitScoreDataset(args.train, train_tf), batch_size=args.bs,
                    shuffle=True, num_workers=2)
    va = DataLoader(OutfitScoreDataset(args.val, eval_tf), batch_size=args.bs, num_workers=2)

    model = OutfitScorer(pretrained=True).to(device)
    loss_fn = nn.SmoothL1Loss()  # aykırı puanlara MSE'den daha dayanıklı
    best = float("inf")
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)

    for epoch in range(args.epochs):
        if epoch == 0:
            model.freeze_backbone(True)
            opt = torch.optim.AdamW(filter(lambda p: p.requires_grad, model.parameters()),
                                    lr=1e-3, weight_decay=1e-4)
        elif epoch == args.freeze_epochs:
            model.freeze_backbone(False)
            opt = torch.optim.AdamW(model.parameters(), lr=1e-4, weight_decay=1e-4)

        tl, tmae, _ = run_epoch(model, tr, loss_fn, device, opt)
        vl, vmae, vrho = run_epoch(model, va, loss_fn, device)
        print(f"epoch {epoch+1:02d} | train loss {tl:.3f} mae {tmae:.3f} "
              f"| val loss {vl:.3f} mae {vmae:.3f} spearman {vrho:.3f}")
        if vmae < best:
            best = vmae
            torch.save(model.state_dict(), args.out)
            print(f"  -> en iyi model kaydedildi ({args.out})")


if __name__ == "__main__":
    main()
