"""Renk paleti çıkarma ve renk uyumu (color harmony) özellikleri.

Bu modül derin öğrenme DEĞİLDİR; CNN skor modeline ek (yardımcı) özellik üretir ve
kullanıcıya açıklama yazmak için kullanılır. Rapor için: "el ile tasarlanmış renk
özellikleri + CNN görsel özellikleri birleştirildi (feature fusion)".

Sadece numpy + Pillow kullanır.
"""
from __future__ import annotations

import colorsys
from dataclasses import dataclass

import numpy as np
from PIL import Image

from .patterns import PATTERN_DIM, pattern_clash, pattern_hist

N_COLORS = 5
# her renk için (h, s, v, ağırlık) + harmony + trend + desen histogramı + desen çatışması
AUX_DIM = N_COLORS * 4 + 2 + PATTERN_DIM + 1


@dataclass
class PaletteColor:
    rgb: tuple[int, int, int]
    weight: float  # görüntüdeki oran (0-1)

    @property
    def hex(self) -> str:
        return "#{:02X}{:02X}{:02X}".format(*self.rgb)

    @property
    def hsv(self) -> tuple[float, float, float]:
        r, g, b = (c / 255 for c in self.rgb)
        return colorsys.rgb_to_hsv(r, g, b)  # h: 0-1, s: 0-1, v: 0-1


def extract_palette(img: Image.Image, k: int = N_COLORS, iters: int = 15,
                    seed: int = 0, ignore_bg: bool = False,
                    mask: np.ndarray | None = None) -> list[PaletteColor]:
    """K-means ile baskın renkleri bulur (ağırlığa göre büyükten küçüğe).

    ignore_bg=True: beyaz zeminli ürün kolajlarında (Polyvore) neredeyse beyaz
    pikselleri atar; yoksa zemin en baskın "renk" olur.
    mask: (H, W) bool; verilirse sadece True pikseller (ör. kıyafet) kullanılır.
    """
    small = img.convert("RGB").resize((96, 96))
    px = np.asarray(small, dtype=np.float32).reshape(-1, 3)
    if mask is not None:
        m = np.asarray(Image.fromarray(mask.astype(np.uint8) * 255).resize((96, 96), Image.NEAREST)) > 127
        if m.sum() >= k * 10:
            px = px[m.reshape(-1)]
    if ignore_bg:
        fg = px[~(px > 240).all(1)]
        if len(fg) >= k * 10:
            px = fg

    rng = np.random.default_rng(seed)
    centers = px[rng.choice(len(px), size=k, replace=False)]
    for _ in range(iters):
        d = ((px[:, None, :] - centers[None, :, :]) ** 2).sum(-1)
        labels = d.argmin(1)
        for j in range(k):
            members = px[labels == j]
            if len(members):
                centers[j] = members.mean(0)

    counts = np.bincount(labels, minlength=k).astype(np.float32)
    weights = counts / counts.sum()
    order = np.argsort(-weights)
    return [PaletteColor(tuple(int(c) for c in centers[i]), float(weights[i]))
            for i in order]


def _is_neutral(c: PaletteColor) -> bool:
    """Siyah, beyaz, gri, bej gibi nötr renkler her şeyle uyumlu sayılır."""
    h, s, v = c.hsv
    return s < 0.18 or v < 0.15 or (v > 0.92 and s < 0.25)


def _hue_dist(a: float, b: float) -> float:
    """İki ton arasındaki açısal fark (derece, 0-180)."""
    d = abs(a - b) * 360
    return min(d, 360 - d)


def harmony_score(palette: list[PaletteColor]) -> tuple[float, str]:
    """Renk çemberi kurallarına göre 0-1 uyum puanı ve uyum tipi döner.

    Kurallar (renk teorisi):
      - Monokrom / analog: tonlar arası fark < 35°
      - Tamamlayıcı (complementary): ~180° (±25)
      - Triadik: ~120° (±20)
      - Nötrler serbest; 3'ten fazla doygun farklı ton puan düşürür.
    """
    chroma = [c for c in palette if not _is_neutral(c) and c.weight > 0.04]
    if not chroma:
        return 0.85, "nötr"
    if len(chroma) == 1:
        return 0.9, "tek renk + nötr"

    hues = [c.hsv[0] for c in chroma]
    pair_scores, kinds = [], []
    for i in range(len(hues)):
        for j in range(i + 1, len(hues)):
            d = _hue_dist(hues[i], hues[j])
            if d < 35:
                pair_scores.append(1.0); kinds.append("analog")
            elif abs(d - 180) < 25:
                pair_scores.append(0.9); kinds.append("tamamlayıcı")
            elif abs(d - 120) < 20:
                pair_scores.append(0.8); kinds.append("triadik")
            else:
                # kurala uymayan aralık: uzaklığa göre kademeli düşür
                pair_scores.append(0.45); kinds.append("çatışan")

    score = float(np.mean(pair_scores))
    if len(chroma) > 3:
        score -= 0.1 * (len(chroma) - 3)
    # çok doygun ve parlak renklerin hepsi bir aradaysa hafif ceza
    sat = np.mean([c.hsv[1] for c in chroma])
    if sat > 0.75 and len(chroma) >= 3:
        score -= 0.1
    kind = max(set(kinds), key=kinds.count)
    return float(np.clip(score, 0, 1)), kind


def aux_vector(palette: list[PaletteColor], harmony: float, trend: float,
               patterns: list[str] | None = None) -> np.ndarray:
    """CNN modeline verilecek sabit uzunlukta (AUX_DIM) yardımcı özellik vektörü."""
    vec = []
    for i in range(N_COLORS):
        if i < len(palette):
            h, s, v = palette[i].hsv
            vec += [h, s, v, palette[i].weight]
        else:
            vec += [0, 0, 0, 0]
    vec += [harmony, trend]
    pats = patterns or []
    vec += pattern_hist(pats).tolist() + [pattern_clash(pats)]
    return np.asarray(vec, dtype=np.float32)
