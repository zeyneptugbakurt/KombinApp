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

## Eğitim (Derin Öğrenme projesi)

Tüm eğitim **Google Colab**'da tek defterle, baştan sona tekrar üretilebilir şekilde yapılır:
[`notebooks/kombin_colab.ipynb`](notebooks/kombin_colab.ipynb) (Colab'da Dosya → Defteri aç → GitHub,
`zeyneptugbakurt/KombinApp`, branch `zeynep`). Defter sırasıyla:

1. Maryland Polyvore JSON'larını (GitHub) ve görsellerini (Kaggle) indirir.
2. `training.prepare_polyvore` ile 1-5 puan etiketli kolaj verisi (train/val/test) ve Han vd.
   uyumluluk testini, `training.prepare_patterns` ile 7 sınıflı desen verisini üretir.
3. `training.report` ile sınıf dağılımı grafiklerini çizer.
4. Deneyler: D1 kural tabanlı (`training.eval_baseline`), D2 donuk omurga, D3 ince ayar,
   D4 ince ayar + renk/trend/desen (`training.train_scorer`), desen modeli (`training.train_pattern`).
5. `results/summary.csv`, kayıp grafikleri, karışıklık matrisi, hata analizi görselleri üretir.
6. `demo_gradio.py --share` ile canlı demoyu açar.

`results/` klasörünü indirip repoya `ml/results/` olarak ekleyin; sunum bu klasörden dolar:
```bash
cd docs/sunum && npm install && node build_deck.js
```

Mağaza kataloğu (Rüya):
```bash
python -m training.build_catalog_index --catalog data/catalog.csv --imagenet
```

CSV biçimleri `training/datasets.py` dosyasının başında anlatılıyor.

## Dosyalar

| Dosya | İçerik |
|---|---|
| `models/color.py` | K-means renk paleti, renk çemberi uyum kuralları |
| `models/trend.py` | Lab Delta-E ile trend renklerine uzaklık |
| `models/networks.py` | OutfitScorer (1-5), PatternClassifier, EmbeddingNet (CNN) |
| `models/patterns.py` | Desen sınıfları, ürün adından zayıf etiket, desen histogramı |
| `models/features.py` | Renk/trend/desen özellik vektörü ve kural tabanlı puan (Deney 1) |
| `training/metrics.py` | MAE, Spearman, Accuracy, F1, AUC, grafikler |
| `demo_gradio.py` | Canlı demo arayüzü |
| `models/detector.py` | YOLO kıyafet tespiti (ağırlık yoksa tüm görüntü) |
| `models/retrieval.py` | Katalogda kosinüs benzerliği araması |
| `app/pipeline.py` | Uçtan uca analiz |
| `app/main.py` | FastAPI uç noktaları, Firestore'a yazma |
| `data/trends.json` | Sezon renk/desen trendleri (kaynaklı güncelleyin) |
