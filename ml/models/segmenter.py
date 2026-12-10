"""Kişi segmentasyonu: arka planı (duvar, zemin, eşya) renk analizinden çıkarmak için.

torchvision'daki ön-eğitimli DeepLabV3 (MobileNetV3-Large omurga, COCO'nun VOC
sınıflarıyla eğitilmiş) ile her pikselin "insan" olup olmadığı bulunur. Ek paket
gerekmez; ilk çalışmada ~42 MB ağırlık indirilir. Model yüklenemezse veya fotoğrafta
insan yoksa None döner ve servis eski davranışa (tüm görüntü) geri döner.

Ayrıca açık ten rengindeki pikseller (YCrCb kuralı) ve baş bölgesi paletten çıkarılır,
böylece palet büyük ölçüde sadece kıyafetten oluşur.
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
from PIL import Image

PERSON = 15  # VOC sınıf indeksi


@dataclass
class PersonMask:
    mask: np.ndarray                  # (H, W) bool, insan pikselleri
    box: tuple[int, int, int, int]    # insanın sınır kutusu x1, y1, x2, y2

    def garment_mask(self, img: Image.Image, head_frac: float = 0.13) -> np.ndarray:
        """İnsan maskesi - baş bölgesi - ten rengi pikseller."""
        m = self.mask.copy()
        x1, y1, x2, y2 = self.box
        m[: y1 + int(head_frac * (y2 - y1)), :] = False
        ycc = np.asarray(img.convert("YCbCr"), dtype=np.int16)
        cb, cr = ycc[..., 1], ycc[..., 2]
        skin = (cr >= 138) & (cr <= 173) & (cb >= 77) & (cb <= 127)
        # Ten tonu turuncuya yakın (~2-45°). Pembe, bordo, kırmızı gibi mora kayan tonlar YCbCr
        # aralığına girse de giysidir; bunları ten saymayınca paletten düşmüyorlar.
        hue = np.asarray(img.convert("HSV"), dtype=np.int16)[..., 0]  # 0-255 = 0-360°
        skin &= (hue >= 1) & (hue <= 32)
        g = m & ~skin
        # Bej/pembe giysi ten sanılıp çoğu silindiyse ten filtresinden vazgeç
        return g if g.sum() > 0.35 * m.sum() else m

    def masked(self, img: Image.Image, box=None) -> Image.Image:
        """Maske dışını beyaza boyar (eğitimdeki beyaz zeminli ürün görsellerine benzer)."""
        arr = np.asarray(img.convert("RGB")).copy()
        arr[~self.mask] = 255
        out = Image.fromarray(arr)
        return out.crop(box) if box else out


class PersonSegmenter:
    def __init__(self, min_frac: float = 0.03):
        self.min_frac = min_frac
        self.model = None
        try:
            import torch  # noqa: F401
            from torchvision.models.segmentation import (
                DeepLabV3_MobileNet_V3_Large_Weights, deeplabv3_mobilenet_v3_large)
            w = DeepLabV3_MobileNet_V3_Large_Weights.DEFAULT
            self.model = deeplabv3_mobilenet_v3_large(weights=w).eval()
            self.tf = w.transforms()
        except Exception as e:  # noqa: BLE001  (internet yok, torch yok...)
            print(f"[uyarı] kişi segmentasyonu kapalı: {e}")

    def __call__(self, img: Image.Image) -> PersonMask | None:
        if self.model is None:
            return None
        import torch
        img = img.convert("RGB")
        with torch.no_grad():
            out = self.model(self.tf(img).unsqueeze(0))["out"][0]
        small = (out.argmax(0) == PERSON).numpy().astype(np.uint8) * 255
        mask = np.asarray(Image.fromarray(small).resize(img.size, Image.NEAREST)) > 127
        if mask.mean() < self.min_frac:
            return None
        ys, xs = np.where(mask)
        return PersonMask(mask, (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
