"""EmbeddingNet eğitimi (triplet loss ile metrik öğrenme, mağaza eşleştirme için).

Kullanım (ml/ klasöründen):
    python -m training.train_embedding --pairs data/pairs_train.csv --epochs 10

Amaç: aynı ürünün sokak fotoğrafı ile mağaza fotoğrafını embedding uzayında
yakınlaştırmak, farklı ürünleri uzaklaştırmak:
    L = max(0, d(a, p) - d(a, n) + margin)
Değerlendirme: katalogda Recall@1 / Recall@5 (doğru ürün ilk k sonuçta mı?).
"""
from __future__ import annotations

import argparse
from pathlib import Path

import torch
import torch.nn as nn
from torch.utils.data import DataLoader

from models.networks import EmbeddingNet, train_tf
from training.datasets import TripletDataset


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pairs", required=True)
    ap.add_argument("--epochs", type=int, default=10)
    ap.add_argument("--bs", type=int, default=32)
    ap.add_argument("--margin", type=float, default=0.2)
    ap.add_argument("--out", default="weights/embedding_net.pt")
    args = ap.parse_args()

    device = "cuda" if torch.cuda.is_available() else "cpu"
    loader = DataLoader(TripletDataset(args.pairs, train_tf), batch_size=args.bs,
                        shuffle=True, num_workers=2, drop_last=True)
    model = EmbeddingNet(pretrained=True).to(device)
    loss_fn = nn.TripletMarginLoss(margin=args.margin)
    opt = torch.optim.AdamW(model.parameters(), lr=1e-4, weight_decay=1e-4)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)

    for epoch in range(args.epochs):
        model.train()
        total = 0.0
        for a, p, n in loader:
            a, p, n = a.to(device), p.to(device), n.to(device)
            loss = loss_fn(model(a), model(p), model(n))
            opt.zero_grad()
            loss.backward()
            opt.step()
            total += loss.item()
        print(f"epoch {epoch+1:02d} | triplet loss {total/len(loader):.4f}")
        torch.save(model.state_dict(), args.out)


if __name__ == "__main__":
    main()
