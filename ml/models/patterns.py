"""Desen (pattern) etiketleri: Polyvore ürün adlarından zayıf etiket çıkarma ve
desen histogramı.

Polyvore'da desen etiketi yok, ama ürün adları desen içerir ("striped linen shirt",
"floral midi dress"). Anahtar kelime eşleşmesiyle her ürüne en fazla bir desen
sınıfı atanır (zayıf denetim / weak supervision). Birden fazla sınıfa uyan ürün
belirsiz sayılıp atılır. Bu etiketler gürültülüdür; sunumda sınırlılık olarak yazılır.
"""
from __future__ import annotations

import re

import numpy as np

PATTERNS = ["duz", "cizgili", "kareli", "cicekli", "puantiyeli", "hayvan_deseni", "geometrik"]
PATTERN_DIM = len(PATTERNS)

KEYWORDS = {
    "cizgili": r"\b(stripe[sd]?|pinstripe[sd]?|breton)\b",
    "kareli": r"\b(plaid|checks?|checked|gingham|tartan|houndstooth)\b",
    "cicekli": r"\b(floral|flowers?|botanical|rose print)\b",
    "puantiyeli": r"\b(polka|dots?|dotted)\b",
    "hayvan_deseni": r"\b(leopard|zebra|snake|snakeskin|python|cheetah|animal print|tiger print)\b",
    "geometrik": r"\b(geometric|chevron|aztec|ikat|zig ?zag|argyle)\b",
    "duz": r"\b(solid|plain)\b",
}
_RX = {k: re.compile(v) for k, v in KEYWORDS.items()}

# Adında hiç desen kelimesi olmayan giysi "düz" adayı sayılabilir, ama bu kelimeler
# varsa üzerinde baskı/süs olabilir, aday dışı bırakılır.
_NOT_PLAIN = re.compile(
    r"\b(print|printed|pattern|patterned|graphic|logo|embroider(ed|y)|lace|sequin\w*|"
    r"tie[- ]?dye|camo\w*|paisley|jacquard|metallic|beaded|slogan|denim|jean)\b")

# Desen etiketi verilecek Polyvore kategorileri (giysi, ayakkabı, çanta, eşarp).
# Takı, kozmetik, ev eşyası dışarıda.
WEARABLE_CATS = set(range(2, 34)) | set(range(35, 51)) | {104, 105, 343} | set(range(236, 260))


def label_from_name(name: str) -> str | None:
    """Ürün adından tek desen etiketi; belirsiz veya yoksa None."""
    n = name.lower()
    hits = [k for k, rx in _RX.items() if rx.search(n)]
    return hits[0] if len(hits) == 1 else None


def is_plain_candidate(name: str) -> bool:
    n = name.lower()
    return label_from_name(n) is None and not _NOT_PLAIN.search(n)


def pattern_hist(patterns: list[str]) -> np.ndarray:
    """Kombindeki desenlerin normalize histogramı (PATTERN_DIM). Desen yoksa sıfır."""
    v = np.zeros(PATTERN_DIM, dtype=np.float32)
    for p in patterns:
        if p in PATTERNS:
            v[PATTERNS.index(p)] += 1
    s = v.sum()
    return v / s if s else v


def pattern_clash(patterns: list[str]) -> float:
    """Basit stil kuralı: ikiden fazla farklı (düz olmayan) desen genelde çatışır.
    0 = sorun yok, 1 = çok desen karışık."""
    busy = {p for p in patterns if p in PATTERNS and p != "duz"}
    return float(min(max(len(busy) - 1, 0) / 2, 1.0))
