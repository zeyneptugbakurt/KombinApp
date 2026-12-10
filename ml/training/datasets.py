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

import os
import random
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import pandas as pd
import torch
from PIL import Image
from torch.utils.data import Dataset

from models.features import compute_features
from models.patterns import PATTERNS
from models.trend import TrendScorer


def _aux_one(args):
    path, patterns = args
    img = Image.open(path).convert("RGB")
    return compute_features(img, parse_patterns(patterns), TrendScorer(), ignore_bg=True).aux


def aux_table(df: pd.DataFrame, csv_path: str) -> np.ndarray:
    """Renk/trend/desen özelliklerini bir kez hesaplar ve CSV'nin yanına kaydeder.

    Özellikler augmentasyondan bağımsız; her epoch'ta yeniden hesaplamak (K-means) Colab'ın
    2 çekirdekli CPU'sunda eğitimi yavaşlatıyordu. D2/D4 gibi deneyler aynı tabloyu paylaşır.
    """
    cache = Path(str(csv_path) + ".aux.npy")
    if cache.exists():
        arr = np.load(cache)
        if len(arr) == len(df):
            return arr
    jobs = list(zip(df.image_path, df.patterns))
    with Pool(max(os.cpu_count() or 1, 1)) as pool:
        arr = np.stack(pool.map(_aux_one, jobs, chunksize=64)).astype(np.float32)
    np.save(cache, arr)
    return arr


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
        aux = aux_table(self.df, csv_path)
        self.aux = torch.from_numpy(aux if use_aux else np.zeros_like(aux))

    def __len__(self):
        return len(self.df)

    def features(self, idx: int, img: Image.Image | None = None):
        row = self.df.iloc[idx]
        img = img or Image.open(row.image_path).convert("RGB")
        return compute_features(img, parse_patterns(row.patterns), self.trends, ignore_bg=True)

    def __getitem__(self, idx):
        row = self.df.iloc[idx]
        img = Image.open(row.image_path).convert("RGB")
        return (self.tf(img), self.aux[idx], torch.tensor(float(row.score)),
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
