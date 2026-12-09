"""Uçtan uca analiz: fotoğraf -> tespit -> renk/trend -> CNN puanı -> mağaza eşleştirme."""
from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

from models.detector import GarmentDetector
from models.features import compute_features, rule_score
from models.segmenter import PersonSegmenter
from models.retrieval import CatalogIndex
from models.trend import TrendScorer

WEIGHTS = Path(__file__).resolve().parents[1] / "weights"
MODEL_VERSION = "0.2.0"


@dataclass
class AnalysisResult:
    score: float
    color_harmony: float
    trend: float
    palette: list[str]
    patterns: list[str]
    notes: list[str]
    matches: list[dict] = field(default_factory=list)

    def to_firestore(self) -> dict:
        return {
            "score": round(self.score, 2),
            "colorHarmony": round(self.color_harmony, 3),
            "trend": round(self.trend, 3),
            "patterns": self.patterns,
            "palette": self.palette,
            "notes": self.notes,
            "modelVersion": MODEL_VERSION,
        }


class OutfitAnalyzer:
    def __init__(self):
        self.detector = GarmentDetector(WEIGHTS / "yolo_deepfashion2.pt")
        self.segmenter = PersonSegmenter()
        self.trends = TrendScorer()
        self.catalog = CatalogIndex(WEIGHTS / "catalog_index.npz")
        self.scorer = self._load_torch_model("outfit_scorer.pt", "OutfitScorer",
                                             strict_aux=True)
        self.pattern = self._load_torch_model("pattern_classifier.pt", "PatternClassifier")
        self.embedder = self._load_torch_model("embedding_net.pt", "EmbeddingNet")
        if self.embedder is None and self.catalog.ready and self.catalog.emb.shape[1] == 2048:
            # Katalog --imagenet ile indekslendiyse aynı eğitimsiz modeli kullan
            from models.networks import EmbeddingNet
            self.embedder = EmbeddingNet(imagenet_only=True).eval()

    @staticmethod
    def _load_torch_model(fname: str, cls_name: str, strict_aux: bool = False):
        """Ağırlık varsa modeli yükler, yoksa None (servis yine çalışır)."""
        path = WEIGHTS / fname
        if not path.exists():
            return None
        import torch
        from models import networks
        model = getattr(networks, cls_name)(pretrained=False)
        try:
            model.load_state_dict(torch.load(path, map_location="cpu"))
        except RuntimeError as e:  # eski (0-5, desensiz) ağırlık dosyası
            print(f"[uyarı] {fname} yüklenemedi, kural tabanlı puana dönülüyor: {e}")
            return None
        model.eval()
        return model

    def _tensor(self, img: Image.Image):
        from models.networks import eval_tf
        return eval_tf(img.convert("RGB")).unsqueeze(0)

    def analyze(self, img: Image.Image) -> AnalysisResult:
        img = img.convert("RGB")
        # Kişi segmentasyonu: arka planı (duvar, zemin) analizden çıkar
        person = self.segmenter(img)
        detections = self.detector(img, person)

        # Desen (model varsa): her kıyafet bölgesi için; emin olmadığı bölgeyi atla
        patterns: list[str] = []
        if self.pattern is not None:
            import torch
            from models.patterns import PATTERNS
            with torch.no_grad():
                for d in detections:
                    p = torch.softmax(self.pattern(self._tensor(d.crop)), 1)[0]
                    if float(p.max()) >= 0.5:
                        patterns.append(PATTERNS[int(p.argmax())])

        # Renk paleti: kişi varsa sadece kıyafet pikselleri (baş ve ten hariç)
        if person is not None:
            f = compute_features(img, patterns, self.trends, mask=person.garment_mask(img))
            scorer_input = person.masked(img, person.box)  # beyaz zeminli, eğitime benzer
        else:
            garment_crops = [d.crop for d in detections]
            f = compute_features(_concat(garment_crops) if garment_crops else img,
                                 patterns, self.trends)
            scorer_input = img

        # Genel puan (1-5): eğitilmiş CNN varsa o, yoksa kural tabanlı formül (Deney 1)
        if self.scorer is not None:
            import torch
            aux = torch.from_numpy(f.aux).unsqueeze(0)
            with torch.no_grad():
                score = float(self.scorer(self._tensor(scorer_input), aux))
        else:
            score = rule_score(f)
        harmony, harmony_kind, trend, trend_colors = f.harmony, f.harmony_kind, f.trend, f.trend_colors
        palette = f.palette

        # Mağaza eşleştirme
        matches: list[dict] = []
        if self.embedder is not None and self.catalog.ready:
            import torch
            with torch.no_grad():
                for d in detections:
                    q = self.embedder(self._tensor(d.crop))[0].numpy()
                    for m in self.catalog.search(q, d.category, top_k=1):
                        matches.append({"category": d.category, **m.__dict__})

        notes = [f"Renk düzeni: {harmony_kind}."]
        if trend_colors:
            notes.append("Trend renkler: " + ", ".join(trend_colors) + ".")
        if patterns:
            notes.append("Desenler: " + ", ".join(sorted(set(patterns))) + ".")
        if f.clash > 0:
            notes.append("Birden fazla belirgin desen var; birini düz bir parçayla "
                         "dengelemek daha uyumlu durabilir.")
        if harmony < 0.5:
            notes.append("Renkler birbiriyle çatışıyor olabilir; bir parçayı nötr "
                         "bir renkle değiştirmeyi dene.")
        if person is None:
            notes.append("Fotoğrafta kişi bulunamadı; tüm görüntü analiz edildi.")
        if self.scorer is None:
            notes.append("(Geçici puan: CNN modeli henüz eğitilmedi.)")

        return AnalysisResult(
            score=float(np.clip(score, 1, 5)),
            color_harmony=harmony,
            trend=trend,
            palette=[c.hex for c in palette],
            patterns=patterns,
            notes=notes,
            matches=matches,
        )


def _concat(crops: list[Image.Image]) -> Image.Image:
    """Kırpıntıları yan yana tek görüntüde birleştirir (palet çıkarmak için)."""
    h = 256
    resized = [c.resize((max(1, int(c.width * h / max(1, c.height))), h)) for c in crops]
    out = Image.new("RGB", (sum(r.width for r in resized), h))
    x = 0
    for r in resized:
        out.paste(r, (x, 0))
        x += r.width
    return out
