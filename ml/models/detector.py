"""Kıyafet tespiti (detection): fotoğraftaki üst, alt, elbise, ayakkabı... parçalarını bulur.

Önerilen yol: DeepFashion2 veri setiyle ince ayar yapılmış bir YOLO modeli (YOLO da
bir CNN tabanlı tek-aşamalı dedektördür). Eğitim komutu README'de.
Ağırlık dosyası yoksa tüm görüntü tek parça kabul edilir (fallback), böylece servis
model hazır olmadan da çalışır.
"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

from PIL import Image

# DeepFashion2'nin 13 sınıfını uygulamadaki kategorilere eşliyoruz.
DF2_TO_APP = {
    "short_sleeved_shirt": "ust", "long_sleeved_shirt": "ust",
    "short_sleeved_outwear": "dis_giyim", "long_sleeved_outwear": "dis_giyim",
    "vest": "ust", "sling": "ust",
    "shorts": "alt", "trousers": "alt", "skirt": "alt",
    "short_sleeved_dress": "elbise", "long_sleeved_dress": "elbise",
    "vest_dress": "elbise", "sling_dress": "elbise",
}


@dataclass
class Detection:
    category: str
    box: tuple[int, int, int, int]  # x1, y1, x2, y2
    confidence: float
    crop: Image.Image


class GarmentDetector:
    def __init__(self, weights: str | Path = "weights/yolo_deepfashion2.pt",
                 min_conf: float = 0.4):
        self.min_conf = min_conf
        self.model = None
        if Path(weights).exists():
            from ultralytics import YOLO  # isteğe bağlı bağımlılık
            self.model = YOLO(str(weights))

    def __call__(self, img: Image.Image, person=None) -> list[Detection]:
        """person: segmenter.PersonMask (varsa bölgeler insanın kutusuna göre
        hesaplanır ve kırpıntılarda arka plan beyaza boyanır)."""
        img = img.convert("RGB")
        if self.model is None:
            return self._heuristic_regions(img, person)

        res = self.model(img, verbose=False)[0]
        out: list[Detection] = []
        for box, cls, conf in zip(res.boxes.xyxy.tolist(),
                                  res.boxes.cls.tolist(),
                                  res.boxes.conf.tolist()):
            if conf < self.min_conf:
                continue
            name = res.names[int(cls)]
            x1, y1, x2, y2 = (int(v) for v in box)
            out.append(Detection(DF2_TO_APP.get(name, "diger"), (x1, y1, x2, y2),
                                 float(conf), img.crop((x1, y1, x2, y2))))
        return out

    @staticmethod
    def _heuristic_regions(img: Image.Image, person=None) -> list[Detection]:
        """Dedektör yokken (1 haftalık plan) boy fotoğrafını kabaca bölgelere ayırır:
        üst gövde, alt gövde, ayakkabı. Ayakta, önden çekilmiş fotoğraf varsayar.
        Raporda "sezgisel bölgeleme, gelecekte YOLO ile değiştirilecek" diye belirtin."""
        w, h = img.size
        ox, oy = 0, 0
        src = img
        if person is not None:  # kişi kutusuna göre, arka planı beyaz
            x1, y1, x2, y2 = person.box
            ox, oy, w, h = x1, y1, x2 - x1, y2 - y1
            src = person.masked(img)
        regions = [
            ("ust", (0.15, 0.12, 0.85, 0.50)),
            ("alt", (0.15, 0.45, 0.85, 0.85)),
            ("ayakkabi", (0.10, 0.85, 0.90, 1.00)),
        ]
        out = []
        for cat, (x1, y1, x2, y2) in regions:
            box = (ox + int(x1 * w), oy + int(y1 * h), ox + int(x2 * w), oy + int(y2 * h))
            out.append(Detection(cat, box, 0.5, src.crop(box)))
        return out
