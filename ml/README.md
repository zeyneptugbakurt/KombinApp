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

1. Maryland Polyvore JSON'larını (GitHub) ve görsellerini (Hugging Face `Marqo/polyvore`, Apache-2.0) indirir; hesap gerekmez.
2. `training.prepare_polyvore` ile 1-5 puan etiketli kolaj verisi (train/val/test) ve Han vd.
   uyumluluk testini, `training.prepare_patterns` ile 7 sınıflı desen verisini üretir.
3. `training.report` ile sınıf dağılımı grafiklerini çizer.
4. Deneyler: D1 kural tabanlı (`training.eval_baseline`), D2 donuk omurga, D3 ince ayar,
   D4 ince ayar + renk/trend/desen (`training.train_scorer`), desen modeli (`training.train_pattern`).
5. `results/summary.csv`, kayıp grafikleri, karışıklık matrisi, hata analizi görselleri üretir.
6. `demo_gradio.py --share` ile canlı demoyu açar.

`results/` klasörünü indirip repoya `ml/results/` olarak ekleyin.

### Gerçek fotoğraflarda ölçüm (alan farkı)

Uygulamada kullanıcıların puanladığı kombinler gerçek test kümesidir (fotoğraflar kişisel,
repoya girmez):
```bash
export GOOGLE_APPLICATION_CREDENTIALS=~/Desktop/gizli/<anahtar>.json
python -m training.export_app_ratings --min-ratings 2
python -m training.evaluate --csv data/app_real.csv --name gercek_foto
```

### Arka plan temizliği

`models/segmenter.py`: DeepLabV3-MobileNetV3 ile kişi maskesi çıkarılır; renk paleti
sadece kıyafet piksellerinden (baş ve ten hariç) hesaplanır, desen modeli ve CNN'e
arka planı beyaza boyanmış görüntü verilir (eğitimdeki beyaz zeminli ürün görsellerine benzer).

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
| `models/segmenter.py` | Kişi segmentasyonu (arka planı analizden çıkarır) |
| `training/evaluate.py` | Uçtan uca hattı herhangi bir CSV'de ölçer |
| `training/export_app_ratings.py` | Uygulamadaki puanlı kombinleri test kümesine çevirir |
| `models/detector.py` | YOLO kıyafet tespiti (ağırlık yoksa tüm görüntü) |
| `models/retrieval.py` | Katalogda kosinüs benzerliği araması |
| `app/pipeline.py` | Uçtan uca analiz |
| `app/main.py` | FastAPI uç noktaları, Firestore'a yazma |
| `data/trends.json` | Sezon renk/desen trendleri (kaynaklı güncelleyin) |
