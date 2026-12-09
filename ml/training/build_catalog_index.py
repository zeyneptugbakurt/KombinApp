"""Mağaza kataloğundaki her ürün görselinin embedding'ini hesaplayıp
weights/catalog_index.npz dosyasına yazar.

Kullanım (ml/ klasöründen):
    python -m training.build_catalog_index --catalog data/catalog.csv            # eğitilmiş model
    python -m training.build_catalog_index --catalog data/catalog.csv --imagenet # eğitimsiz (hızlı)

catalog.csv sütunları: id,store,name,category,url,image_path
category değerleri uygulamadakiyle aynı olmalı: ust, alt, elbise, dis_giyim, ayakkabi, canta, aksesuar
"""
from __future__ import annotations

import argparse

import numpy as np
import pandas as pd
import torch
from PIL import Image

from models.networks import EmbeddingNet, eval_tf


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--catalog", default="data/catalog.csv")
    ap.add_argument("--weights", default="weights/embedding_net.pt")
    ap.add_argument("--out", default="weights/catalog_index.npz")
    ap.add_argument("--imagenet", action="store_true",
                    help="Eğitilmiş ağırlık yerine ImageNet ResNet50 özelliklerini kullan")
    args = ap.parse_args()

    if args.imagenet:
        model = EmbeddingNet(imagenet_only=True)
    else:
        model = EmbeddingNet(pretrained=False)
        model.load_state_dict(torch.load(args.weights, map_location="cpu"))
    model.eval()

    df = pd.read_csv(args.catalog)
    embs, meta = [], []
    with torch.no_grad():
        for row in df.itertuples():
            x = eval_tf(Image.open(row.image_path).convert("RGB")).unsqueeze(0)
            embs.append(model(x)[0].numpy())
            meta.append({"id": str(row.id), "store": row.store, "name": row.name,
                         "category": row.category, "url": row.url})
    np.savez(args.out, embeddings=np.stack(embs), meta=np.array(meta, dtype=object))
    print(f"{len(meta)} ürün indekslendi -> {args.out}")


if __name__ == "__main__":
    main()
