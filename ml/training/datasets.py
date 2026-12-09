"""Eğitim veri setleri.

Beklenen CSV biçimleri (yollar ml/ klasörüne göre):

outfit_scores.csv   -> image_path,score            (score: 0-5)
patterns.csv        -> image_path,pattern          (pattern: networks.PATTERNS içinden)
pairs.csv           -> anchor_path,positive_path,product_id
                       (anchor = kullanıcı/sokak fotoğrafı kırpıntısı,
                        positive = aynı ürünün mağaza görseli)
"""
from __future__ import annotations

import random

import pandas as pd
import torch
from PIL import Image
from torch.utils.data import Dataset

from models.color import aux_vector, extract_palette, harmony_score
from models.networks import PATTERNS
from models.trend import TrendScorer


class OutfitScoreDataset(Dataset):
    def __init__(self, csv_path: str, transform):
        self.df = pd.read_csv(csv_path)
        self.tf = transform
        self.trends = TrendScorer()
        self._aux_cache: dict[int, torch.Tensor] = {}

    def __len__(self):
        return len(self.df)

    def _aux(self, idx: int, img: Image.Image) -> torch.Tensor:
        # Renk özellikleri augmentasyondan bağımsız, bir kez hesaplanıp önbelleğe alınır.
        if idx not in self._aux_cache:
            pal = extract_palette(img)
            h, _ = harmony_score(pal)
            t, _ = self.trends.score(pal)
            self._aux_cache[idx] = torch.from_numpy(aux_vector(pal, h, t))
        return self._aux_cache[idx]

    def __getitem__(self, idx):
        row = self.df.iloc[idx]
        img = Image.open(row.image_path).convert("RGB")
        return self.tf(img), self._aux(idx, img), torch.tensor(float(row.score))


class PatternDataset(Dataset):
    def __init__(self, csv_path: str, transform):
        self.df = pd.read_csv(csv_path)
        self.tf = transform

    def __len__(self):
        return len(self.df)

    def __getitem__(self, idx):
        row = self.df.iloc[idx]
        img = Image.open(row.image_path).convert("RGB")
        return self.tf(img), PATTERNS.index(row.pattern)


class TripletDataset(Dataset):
    """(anchor, positive, negative) üçlüleri. Negatif, farklı bir üründen rastgele seçilir."""

    def __init__(self, csv_path: str, transform):
        self.df = pd.read_csv(csv_path)
        self.tf = transform
        self.products = self.df.product_id.unique().tolist()
        self.by_product = self.df.groupby("product_id").positive_path.apply(list).to_dict()

    def __len__(self):
        return len(self.df)

    def _load(self, p):
        return self.tf(Image.open(p).convert("RGB"))

    def __getitem__(self, idx):
        row = self.df.iloc[idx]
        neg_pid = row.product_id
        while neg_pid == row.product_id:
            neg_pid = random.choice(self.products)
        neg_path = random.choice(self.by_product[neg_pid])
        return self._load(row.anchor_path), self._load(row.positive_path), self._load(neg_path)
