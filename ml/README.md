# Kombin AI servisi

## Kurulum

```bash
cd ml
python -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt
```
GPU yoksa eğitimi **Google Colab**'da yapın (repo'yu Colab'a klonlayın, `weights/*.pt`
dosyalarını Drive'a kaydedin).

## Servisi çalıştır

```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
- http://localhost:8000/docs adresinde Swagger arayüzü açılır.
- `/analyze-image` ile Firebase olmadan fotoğraf yükleyip test edebilirsiniz.
- Model ağırlıkları yokken servis yine çalışır: puan geçici olarak renk + trend
  formülünden hesaplanır.

Firebase'e yazması için: Firebase Console → Proje ayarları → Hizmet hesapları →
"Yeni özel anahtar oluştur". İnen JSON'u repo **dışında** saklayın:
```bash
export GOOGLE_APPLICATION_CREDENTIALS=~/gizli/kombin-service-account.json
```

## Eğitim

```bash
# 1) Kombin puanlama modeli (Rüya)
python -m training.train_scorer --train data/outfit_scores_train.csv --val data/outfit_scores_val.csv

# 2) Mağaza kataloğu indeksi (Rüya). 1 haftalık planda eğitimsiz yol:
#    python -m training.build_catalog_index --catalog data/catalog.csv --imagenet
#    Zaman kalırsa triplet eğitimi:
python -m training.train_embedding --pairs data/pairs_train.csv
python -m training.build_catalog_index --catalog data/catalog.csv

# 3) (Sonraya) Kıyafet dedektörü - DeepFashion2'yi YOLO formatına çevirdikten sonra:
yolo detect train data=data/deepfashion2.yaml model=yolov8n.pt epochs=30 imgsz=640
cp runs/detect/train/weights/best.pt weights/yolo_deepfashion2.pt
```

CSV biçimleri `training/datasets.py` dosyasının başında anlatılıyor.

## Dosyalar

| Dosya | İçerik |
|---|---|
| `models/color.py` | K-means renk paleti, renk çemberi uyum kuralları |
| `models/trend.py` | Lab Delta-E ile trend renklerine uzaklık |
| `models/networks.py` | OutfitScorer, PatternClassifier, EmbeddingNet (CNN) |
| `models/detector.py` | YOLO kıyafet tespiti (ağırlık yoksa tüm görüntü) |
| `models/retrieval.py` | Katalogda kosinüs benzerliği araması |
| `app/pipeline.py` | Uçtan uca analiz |
| `app/main.py` | FastAPI uç noktaları, Firestore'a yazma |
| `data/trends.json` | Sezon renk/desen trendleri (kaynaklı güncelleyin) |
