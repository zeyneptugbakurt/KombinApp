"""Derin öğrenme modelleri (PyTorch). Hepsi CNN tabanlı, ImageNet ön-eğitimli
omurga (backbone) üzerinde transfer öğrenme ile eğitilir.

1) OutfitScorer      : Kombin fotoğrafı + renk/trend/desen özellikleri -> 1-5 puan (regresyon)
2) PatternClassifier : Kıyafet kırpıntısı -> desen sınıfı (düz, çizgili, çiçekli...)
3) EmbeddingNet      : Kıyafet kırpıntısı -> 256 boyutlu birim vektör (mağaza ürünü
                       eşleştirme için, triplet loss ile metrik öğrenme)
"""
from __future__ import annotations

import torch
import torch.nn as nn
import torch.nn.functional as F
from torchvision import models, transforms

from .color import AUX_DIM
from .patterns import PATTERNS

SCORE_MIN, SCORE_MAX = 1.0, 5.0

IMAGENET_MEAN = [0.485, 0.456, 0.406]
IMAGENET_STD = [0.229, 0.224, 0.225]

eval_tf = transforms.Compose([
    transforms.Resize((224, 224)),
    transforms.ToTensor(),
    transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
])

train_tf = transforms.Compose([
    transforms.RandomResizedCrop(224, scale=(0.75, 1.0)),
    transforms.RandomHorizontalFlip(),
    # DİKKAT: ColorJitter'da hue değiştirmiyoruz, çünkü renk etiketin parçası.
    transforms.ColorJitter(brightness=0.15, contrast=0.15),
    transforms.ToTensor(),
    transforms.Normalize(IMAGENET_MEAN, IMAGENET_STD),
])


def _efficientnet_b0(pretrained: bool) -> tuple[nn.Module, int]:
    w = models.EfficientNet_B0_Weights.DEFAULT if pretrained else None
    m = models.efficientnet_b0(weights=w)
    return m.features, 1280


class OutfitScorer(nn.Module):
    """CNN görsel özellikleri ile el yapımı renk/trend özelliklerini birleştirir
    (late fusion) ve 1-5 aralığında puan üretir.

    Mimari: EfficientNet-B0 (MBConv blokları, 1280-d) -> global ortalama havuzlama
    -> [görsel 1280 | yardımcı 30 -> 64] birleştirme -> 256 -> 1 -> sigmoid ölçekleme.
    """

    def __init__(self, pretrained: bool = True, aux_dim: int = AUX_DIM):
        super().__init__()
        self.backbone, feat_dim = _efficientnet_b0(pretrained)
        self.pool = nn.AdaptiveAvgPool2d(1)
        self.aux_proj = nn.Sequential(nn.Linear(aux_dim, 64), nn.ReLU())
        self.head = nn.Sequential(
            nn.Dropout(0.3),
            nn.Linear(feat_dim + 64, 256),
            nn.ReLU(),
            nn.Dropout(0.2),
            nn.Linear(256, 1),
        )

    def freeze_backbone(self, freeze: bool = True):
        for p in self.backbone.parameters():
            p.requires_grad = not freeze

    def logit(self, img: torch.Tensor, aux: torch.Tensor) -> torch.Tensor:
        """Sigmoid öncesi ham çıktı z (uyumlu/uyumsuz için ikili kayıpta kullanılır)."""
        f = self.pool(self.backbone(img)).flatten(1)
        x = torch.cat([f, self.aux_proj(aux)], dim=1)
        return self.head(x).squeeze(1)

    def forward(self, img: torch.Tensor, aux: torch.Tensor) -> torch.Tensor:
        return SCORE_MIN + torch.sigmoid(self.logit(img, aux)) * (SCORE_MAX - SCORE_MIN)


class PatternClassifier(nn.Module):
    """Tek kıyafet görseli -> 7 desen sınıfı (EfficientNet-B0 + doğrusal sınıflandırıcı)."""

    def __init__(self, n_classes: int = len(PATTERNS), pretrained: bool = True):
        super().__init__()
        self.backbone, feat_dim = _efficientnet_b0(pretrained)
        self.pool = nn.AdaptiveAvgPool2d(1)
        self.fc = nn.Sequential(nn.Dropout(0.3), nn.Linear(feat_dim, n_classes))

    def freeze_backbone(self, freeze: bool = True):
        for p in self.backbone.parameters():
            p.requires_grad = not freeze

    def forward(self, x):
        return self.fc(self.pool(self.backbone(x)).flatten(1))


class EmbeddingNet(nn.Module):
    """ResNet50 omurga + projeksiyon; çıktı L2-normalize edilir, böylece
    iki ürün arasındaki benzerlik = kosinüs benzerliği = iç çarpım."""

    def __init__(self, dim: int = 256, pretrained: bool = True,
                 imagenet_only: bool = False):
        """imagenet_only=True: eğitim yapmadan, ImageNet özelliklerini (2048-d)
        doğrudan kullanır. 1 haftalık planda başlangıç/baseline budur."""
        super().__init__()
        w = models.ResNet50_Weights.DEFAULT if (pretrained or imagenet_only) else None
        r = models.resnet50(weights=w)
        self.backbone = nn.Sequential(*list(r.children())[:-1])  # fc hariç
        self.proj = nn.Identity() if imagenet_only else nn.Linear(2048, dim)

    def forward(self, x):
        f = self.backbone(x).flatten(1)
        return F.normalize(self.proj(f), dim=1)
