"""OutfitScorer eğitimi (CNN + renk/trend/desen özellik birleşimi, 1-5 regresyon).

Kullanım (ml/ klasöründen):
    python -m training.train_scorer --name d3_finetune_aux \
        --train data/outfit_scores_train.csv --val data/outfit_scores_val.csv \
        --test data/outfit_scores_test.csv --compat data/compat_test.csv

Deneyler (sunumdaki tablo):
    d2_frozen      : --freeze-epochs 99   (omurga hep donuk, sadece baş eğitilir)
    d3_finetune    : --no-aux             (ince ayar, sadece görsel)
    d4_finetune_aux: varsayılan            (ince ayar + renk/trend/desen özellikleri)

İki aşamalı transfer öğrenme:
  1) İlk `--freeze-epochs` (2) boyunca omurga donuk, sadece baş (head) eğitilir (lr 1e-3).
  2) Sonra tüm ağ ince ayarlanır: omurga 1e-4, baş 5e-4, kosinüs azalma.
Kayıp: Smooth L1 (1-5 puan) + ikili çapraz entropi (uyumlu mu?), bkz. HybridLoss.
Model seçimi ve erken durdurma: doğrulama AUC'si `--patience` epoch iyileşmezse.
Çıktılar results/<name>/: history.json, loss.png, metrics.json, *_preds.csv
"""
from __future__ import annotations

import argparse
import random
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import DataLoader

from models.networks import OutfitScorer, eval_tf, train_tf
from training.datasets import OutfitScoreDataset
from training.metrics import plot_history, save_json, score_metrics


def seed_all(seed: int):
    random.seed(seed)
    np.random.seed(seed)
    torch.manual_seed(seed)
    torch.cuda.manual_seed_all(seed)


def loader(csv, tf, use_aux, bs, shuffle, workers):
    ds = OutfitScoreDataset(csv, tf, use_aux=use_aux)
    return DataLoader(ds, batch_size=bs, shuffle=shuffle, num_workers=workers,
                      persistent_workers=workers > 0, pin_memory=torch.cuda.is_available())


class HybridLoss(nn.Module):
    """Smooth L1 (1-5 puan regresyonu) + lambda * ikili çapraz entropi (uyumlu mu?).

    Sadece regresyon kaybıyla model tüm tahminleri ortalamaya (~2,5) sıkıştırıyordu
    (hızlı mod hata analizi). İkili terim, uyumlu ve uyumsuz kombinleri ayıran sigmoid
    öncesi çıktıyı doğrudan güçlendirir; puan yine 1 + 4*sigmoid(z) olarak okunur.
    """

    def __init__(self, bce_weight: float = 1.0):
        super().__init__()
        self.reg = nn.SmoothL1Loss()  # aykırı puanlara MSE'den daha dayanıklı
        self.bce = nn.BCEWithLogitsLoss()
        self.w = bce_weight

    def forward(self, z, y, lab):
        score = 1 + 4 * torch.sigmoid(z)
        return self.reg(score, y) + self.w * self.bce(z, lab.float())


def run_epoch(model, dl, loss_fn, device, optimizer=None, scaler=None):
    train = optimizer is not None
    model.train(train)
    preds, targets, labels, total = [], [], [], 0.0
    for img, aux, y, lab in dl:
        img, aux, y, labd = img.to(device), aux.to(device), y.to(device), lab.to(device)
        with torch.set_grad_enabled(train), torch.autocast(device, enabled=device == "cuda"):
            z = model.logit(img, aux).float()
            loss = loss_fn(z, y, labd)
            out = 1 + 4 * torch.sigmoid(z)
        if train:
            optimizer.zero_grad()
            scaler.scale(loss).backward()
            scaler.step(optimizer)
            scaler.update()
        total += loss.item() * len(y)
        preds += out.detach().float().cpu().tolist()
        targets += y.cpu().tolist()
        labels += lab.tolist()
    m = score_metrics(preds, targets, labels)
    m["loss"] = total / len(targets)
    return m, (preds, targets, labels)


def save_preds(dl, preds, out: Path):
    df = dl.dataset.df.copy()
    df["pred"] = np.round(preds, 3)
    df["abs_err"] = (df.pred - df.score).abs().round(3)
    df.sort_values("abs_err", ascending=False).to_csv(out, index=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", default="d4_finetune_aux")
    ap.add_argument("--train", required=True)
    ap.add_argument("--val", required=True)
    ap.add_argument("--test", default="")
    ap.add_argument("--compat", default="", help="Han vd. uyumluluk testi CSV'si")
    ap.add_argument("--epochs", type=int, default=12)
    ap.add_argument("--freeze-epochs", type=int, default=2)
    ap.add_argument("--no-aux", action="store_true")
    ap.add_argument("--bs", type=int, default=32)
    ap.add_argument("--lr-head", type=float, default=1e-3)
    ap.add_argument("--lr-ft", type=float, default=1e-4)
    ap.add_argument("--patience", type=int, default=4)
    ap.add_argument("--bce-weight", type=float, default=1.0,
                    help="ikili kayıp ağırlığı (0 = sadece regresyon, eski davranış)")
    ap.add_argument("--select", default="auc", choices=["auc", "mae"],
                    help="en iyi modeli val AUC (ayırma) ya da val MAE ile seç")
    ap.add_argument("--workers", type=int, default=2)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--results", default="results")
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    seed_all(args.seed)
    device = "cuda" if torch.cuda.is_available() else "cpu"
    use_aux = not args.no_aux
    res = Path(args.results) / args.name
    res.mkdir(parents=True, exist_ok=True)
    out = Path(args.out or f"weights/{args.name}.pt")
    out.parent.mkdir(parents=True, exist_ok=True)

    tr = loader(args.train, train_tf, use_aux, args.bs, True, args.workers)
    va = loader(args.val, eval_tf, use_aux, args.bs, False, args.workers)

    model = OutfitScorer(pretrained=True).to(device)
    loss_fn = HybridLoss(args.bce_weight)
    scaler = torch.amp.GradScaler("cuda", enabled=device == "cuda")
    # MAE ile seçim ortalamaya yakın, temkinli modeli ödüllendirir; varsayılan val AUC
    sign = -1 if args.select == "auc" else 1
    history, best, bad = [], float("inf"), 0
    opt = sched = None

    for epoch in range(args.epochs):
        if epoch == 0:
            model.freeze_backbone(True)
            opt = torch.optim.AdamW(filter(lambda p: p.requires_grad, model.parameters()),
                                    lr=args.lr_head, weight_decay=1e-4)
        elif epoch == args.freeze_epochs:
            model.freeze_backbone(False)
            # Ayrık öğrenme oranı: ön-eğitimli omurga yavaş, yeni baş katmanlar hızlı
            bb = list(model.backbone.parameters())
            ids = {id(p) for p in bb}
            head = [p for p in model.parameters() if id(p) not in ids]
            opt = torch.optim.AdamW([{"params": bb, "lr": args.lr_ft},
                                     {"params": head, "lr": args.lr_ft * 5}], weight_decay=1e-4)
            sched = torch.optim.lr_scheduler.CosineAnnealingLR(
                opt, T_max=max(args.epochs - args.freeze_epochs, 1))

        t0 = time.time()
        trm, _ = run_epoch(model, tr, loss_fn, device, opt, scaler)
        vam, _ = run_epoch(model, va, loss_fn, device)
        if sched:
            sched.step()
        row = {"epoch": epoch + 1, **{f"train_{k}": v for k, v in trm.items()},
               **{f"val_{k}": v for k, v in vam.items()}}
        history.append(row)
        print(f"epoch {epoch+1:02d} ({time.time()-t0:.0f}s) | train loss {trm['loss']:.3f} "
              f"mae {trm['mae']:.3f} | val loss {vam['loss']:.3f} mae {vam['mae']:.3f} "
              f"spearman {vam['spearman']:.3f} auc {vam.get('auc', float('nan')):.3f} "
              f"f1 {vam.get('f1', float('nan')):.3f}")
        crit = sign * vam[args.select]
        if crit < best:
            best, bad = crit, 0
            torch.save(model.state_dict(), out)
            print(f"  -> en iyi model kaydedildi ({out})")
        else:
            bad += 1
            if bad >= args.patience:
                print("  erken durdurma")
                break

    save_json(history, res / "history.json")
    plot_history(history, ["loss", "mae", "auc"], res / "loss.png", args.name)

    # En iyi ağırlıklarla son değerlendirme
    model.load_state_dict(torch.load(out, map_location=device))
    final = {"name": args.name, "use_aux": use_aux, "freeze_epochs": args.freeze_epochs,
             "epochs_run": len(history), "select": args.select, "best_val": sign * best,
             "bce_weight": args.bce_weight,
             "params": sum(p.numel() for p in model.parameters())}
    for split, csv in (("val", args.val), ("test", args.test), ("compat", args.compat)):
        if not csv:
            continue
        dl = va if split == "val" else loader(csv, eval_tf, use_aux, args.bs, False, args.workers)
        m, (p, _, _) = run_epoch(model, dl, loss_fn, device)
        final[split] = m
        save_preds(dl, p, res / f"{split}_preds.csv")
        print(split, {k: round(v, 4) for k, v in m.items() if isinstance(v, float)})
    save_json(final, res / "metrics.json")


if __name__ == "__main__":
    main()
