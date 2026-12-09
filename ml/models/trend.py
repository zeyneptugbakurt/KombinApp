"""Yılın trend renk ve desenlerine uyum puanı.

Trendler `data/trends.json` dosyasından okunur; her sezon bu dosya güncellenir.
Renk benzerliği CIE Lab uzayında Delta-E (CIE76) ile ölçülür, çünkü Lab
insan gözünün algıladığı renk farkına RGB'den çok daha yakındır.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np

from .color import PaletteColor

DEFAULT_TRENDS = Path(__file__).resolve().parents[1] / "data" / "trends.json"


def _hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))  # type: ignore[return-value]


def _rgb_to_lab(rgb) -> np.ndarray:
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805],
                  [0.2126, 0.7152, 0.0722],
                  [0.0193, 0.1192, 0.9505]])
    xyz = m @ c / np.array([0.95047, 1.0, 1.08883])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.array([116 * f[1] - 16, 500 * (f[0] - f[1]), 200 * (f[1] - f[2])])


def delta_e(rgb1, rgb2) -> float:
    return float(np.linalg.norm(_rgb_to_lab(rgb1) - _rgb_to_lab(rgb2)))


class TrendScorer:
    def __init__(self, path: Path = DEFAULT_TRENDS):
        cfg = json.loads(Path(path).read_text(encoding="utf-8"))
        self.season = cfg["season"]
        self.colors = [(c["name"], _hex_to_rgb(c["hex"]), c.get("weight", 1.0))
                       for c in cfg["colors"]]
        self.patterns = {p["name"]: p.get("weight", 1.0) for p in cfg["patterns"]}

    def color_score(self, palette: list[PaletteColor]) -> tuple[float, list[str]]:
        """Paletteki her rengin en yakın trend rengine benzerliği, ağırlıklı ortalama."""
        total, matched = 0.0, []
        for pc in palette:
            best_sim, best_name = 0.0, None
            for name, rgb, w in self.colors:
                # Delta-E < 10 çok yakın, > 40 alakasız kabul edilir
                sim = float(np.clip(1 - (delta_e(pc.rgb, rgb) - 10) / 30, 0, 1)) * w
                if sim > best_sim:
                    best_sim, best_name = sim, name
            total += pc.weight * best_sim
            if best_sim > 0.6 and best_name and best_name not in matched:
                matched.append(best_name)
        return float(np.clip(total, 0, 1)), matched

    def pattern_score(self, patterns: list[str]) -> float:
        if not patterns:
            return 0.5  # desen modeli yoksa nötr
        return float(np.mean([self.patterns.get(p, 0.3) for p in patterns]))

    def score(self, palette, patterns: list[str] | None = None) -> tuple[float, list[str]]:
        c, matched = self.color_score(palette)
        p = self.pattern_score(patterns or [])
        return 0.7 * c + 0.3 * p, matched
