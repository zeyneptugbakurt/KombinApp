"""Mağaza ürünü eşleştirme: kıyafet kırpıntısının embedding'ini katalogdaki
ürünlerin embedding'leriyle karşılaştırır (kosinüs benzerliği, en yakın komşu).

Katalog küçük (birkaç yüz - birkaç bin ürün) olduğu için numpy ile kaba kuvvet arama
yeterli. Büyürse FAISS kullanılabilir.
"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

import numpy as np


@dataclass
class ProductMatch:
    product_id: str
    store: str
    name: str
    category: str
    url: str
    similarity: float


class CatalogIndex:
    def __init__(self, index_path: str | Path = "weights/catalog_index.npz"):
        self.ready = Path(index_path).exists()
        if not self.ready:
            return
        data = np.load(index_path, allow_pickle=True)
        self.emb = data["embeddings"].astype(np.float32)  # (N, D), L2-normalize
        self.meta = list(data["meta"])  # dict listesi

    def search(self, query: np.ndarray, category: str | None = None,
               top_k: int = 3, min_sim: float = 0.55) -> list[ProductMatch]:
        if not self.ready:
            return []
        sims = self.emb @ query.astype(np.float32)
        order = np.argsort(-sims)
        out: list[ProductMatch] = []
        for i in order:
            m = self.meta[i]
            if category and category not in ("tum_kombin", "diger") \
                    and m["category"] != category:
                continue
            if sims[i] < min_sim:
                break
            out.append(ProductMatch(m["id"], m["store"], m["name"], m["category"],
                                    m["url"], float(sims[i])))
            if len(out) >= top_k:
                break
        return out
