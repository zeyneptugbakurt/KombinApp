"""Eğitim veri setleri.

Beklenen CSV biçimleri (yollar ml/ klasörüne göre veya mutlak):

outfit_scores.csv   -> image_path,score,label,patterns
                       score: 1-5 hedef puan, label: 1 gerçek / 0 bozulmuş kombin,
                       patterns: parçaların desenleri, ";" ile ayrılmış (boş olabilir)
                       (label ve patterns sütunları isteğe bağlı)
patterns.csv        -> image_path,pattern          (pattern: models.patterns.PATTERNS içinden)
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

from models.features import compute_features
from models.patterns import PATTERNS
from models.trend import TrendScorer


def parse_patterns(v) -> list[str]:
    if not isinstance(v, str) or not v:
        return []
    return [p for p in v.split(";") if p]


class OutfitScoreDataset(Dataset):
    """use_aux=False: yardımcı özellikler sıfırlanır (ablasyon: sadece CNN)."""

    def __init__(self, csv_path: str, transform, use_aux: bool = True):
        self.df = pd.read_csv(csv_path)
        if "label" not in self.df:
            self.df["label"] = (self.df.score >= 2.0).astype(int)
        if "patterns" not in self.df:
            self.df["patterns"] = ""
        self.tf = transform
        self.use_aux = use_aux
        self.trends = TrendScorer()
        self._aux_cache: dict[int, torch.Tensor] = {}

    def __len__(self):
        return len(self.df)

    def features(self, idx: int, img: Image.Image | None = None):
        row = self.df.iloc[idx]
        img = img or Image.open(row.image_path).convert("RGB")
        return compute_features(img, parse_patterns(row.patterns), self.trends, ignore_bg=True)

    def _aux(self, idx: int, img: Image.Image) -> torch.Tensor:
        # Renk/desen özellikleri augmentasyondan bağımsız, bir kez hesaplanıp önbelleğe alınır.
        if idx not in self._aux_cache:
            aux = torch.from_numpy(self.features(idx, img).aux)
            self._aux_cache[idx] = aux if self.use_aux else torch.zeros_like(aux)
        return self._aux_cache[idx]

    def __getitem__(self, idx):
        row = self.df.iloc[idx]
        img = Image.open(row.image_path).convert("RGB")
        return (self.tf(img), self._aux(idx, img), torch.tensor(float(row.score)),
                torch.tensor(int(row.label)))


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
