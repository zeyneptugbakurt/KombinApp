"""El ile tasarlanmış özellikler: renk paleti + renk uyumu + trend + desen.

Hem eğitimde (training/datasets.py), hem servis/demoda (app/pipeline.py), hem de
eğitimsiz kural tabanlı karşılaştırma modelinde (Deney 1) aynı fonksiyon kullanılır.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
from PIL import Image

from .color import aux_vector, extract_palette, harmony_score
from .patterns import pattern_clash
from .trend import TrendScorer


@dataclass
class HandFeatures:
    palette: list
    harmony: float
    harmony_kind: str
    trend: float
    trend_colors: list[str]
    patterns: list[str]
    clash: float
    aux: np.ndarray


def compute_features(img: Image.Image, patterns: list[str], trends: TrendScorer,
                     ignore_bg: bool = False, mask: np.ndarray | None = None) -> HandFeatures:
    pal = extract_palette(img, ignore_bg=ignore_bg, mask=mask)
    h, kind = harmony_score(pal)
    t, tcolors = trends.score(pal, patterns)
    return HandFeatures(pal, h, kind, t, tcolors, patterns, pattern_clash(patterns),
                        aux_vector(pal, h, t, patterns))


def rule_score(f: HandFeatures) -> float:
    """Deney 1 (eğitimsiz taban çizgisi): renk teorisi + trend + desen kuralı -> 1-5."""
    s = 1.0 + 4.0 * (0.6 * f.harmony + 0.4 * f.trend) - 0.5 * f.clash
    return float(np.clip(s, 1.0, 5.0))
