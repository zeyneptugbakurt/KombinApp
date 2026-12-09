# AI Araştırması: Kombin Puanlama ve Parçaların Mağazasını Bulma

Hazırlanma: 8 Aralık 2026 · Teslim: 15 Aralık 2026 · Sorumlu (DL tarafı): Rüya Taştan

---

## 0. Kısa sonuç (önce bunu okuyun)

1. **Puanlama verisi: Maryland Polyvore** (21.889 gerçek kombin, her kombinde **beğeni sayısı**
   var, Apache-2.0 lisanslı, form doldurmadan indiriliyor). Puan etiketi yok ama türetiyoruz:
   gerçek kombin = beğeniye göre 3-5 puan, parçaları karıştırılmış sahte kombin = 1 puan.
   Bunu yapan script hazır: `ml/training/prepare_polyvore.py` (sahte veriyle test edildi).
2. **Model değişmiyor:** EfficientNet-B0 tabanlı OutfitScorer (CNN), Colab T4 GPU'da eğitilecek,
   3 deney yapılacak.
3. **Mağaza bulma:** Elle toplanmış ~100 ürünlük katalog + eğitimsiz CNN embedding (ResNet50).
   Ek deney olarak **CLIP (ResNet50 omurgalı)** ile sıfır-atış eşleştirme denenebilir; yine CNN
   olduğu için ders şartını bozmaz.
4. **Google Lens benzeri bir API kullanmayın** (ücretli, ders için "model" sayılmaz). İsterseniz
   uygulamaya sadece "Google Lens'te ara" bağlantısı konabilir.
5. **Trendyol/Zara'dan toplu otomatik kazıma yapmayın.** ~100 ürünü elle, sadece link + bir görsel
   olarak toplayın, kataloğu ve görselleri herkese açık yayımlamayın.

---

## 1. Kombin puanlama için veri setleri

| Veri seti | İçerik | Puan / etiket | Erişim | 1 hafta için uygun mu? |
|---|---|---|---|---|
| **Maryland Polyvore** (Han vd. 2017) | 21.889 kombin (train 17.316 / val 1.497 / test 3.076), parça görselleri | Her kombin ve parça için **likes**, views; ayrıca 7.000 satırlık uyumlu/uyumsuz test listesi ve boşluk doldurma (FITB) testi | GitHub'dan JSON + Kaggle'dan görseller, form yok. Lisans Apache-2.0 | **Evet, önerilen** |
| Polyvore Outfits (Vasileva vd. 2018) | 68.306 kombin, 251.008 parça (disjoint sürüm: 35.140 kombin) | Uyumluluk + FITB, puan yok | Bazı kopyaları Hugging Face'te (`owj0421/polyvore`), lisans "other" (orijinal koşullar) | Olur ama daha büyük, likes yok |
| Fashion144k (Simo-Serra vd. 2015) | Chictopia'dan gerçek kişi fotoğrafları | Oy/beğeni sayısı (gerçek "moda puanı") | Yazarlardan istemek gerekiyor, hızlı erişim garantisi yok | Bekleyecek zaman yok |
| IQON3000 | Japon IQON sitesinden kombinler | Kullanıcı-kombin ilişkisi, kişiselleştirme odaklı | Doküman sayfasında indirme bilgisi net değil | Hayır |
| DeepFashion2 | 491.895 görsel, 13 kıyafet sınıfı | Tespit/segmentasyon, puan yok | Google Form ile şifre isteniyor | Puanlama için değil |
| Kendi etiketiniz | Uygulamadaki 20-50 demo kombin | İkiniz 1-5 puan verirsiniz | Hemen | **Sadece test için** (aşağıda) |

**Önemli fark:** Polyvore'daki görseller beyaz zeminli ürün fotoğrafları; uygulamada ise
insanlar üzerinde giyilmiş kombin fotoğrafları yükleniyor. Bu "alan farkı" (domain gap)
raporda sınırlılık olarak yazılmalı. Çözüm önerisi: uygulamadan 30-50 gerçek fotoğrafı ikiniz
puanlayıp modeli bunlarda da test edin (MAE ve Spearman), sonucu ayrı satır olarak verin.

### 1.1 Puan etiketi yokken nasıl türetilir?

Literatürde standart yol: **gerçek kombinler "uyumlu", parçaları rastgele değiştirilmiş kombinler
"uyumsuz"** kabul edilir (Polyvore Outfits ve Maryland Polyvore'un uyumluluk testleri de böyle
kurulmuş). Bizim regresyon modelimize uyması için:

| Örnek | Hedef puan | Neden |
|---|---|---|
| Gerçek kombin | `3 + 2 × yüzdelik(log(1 + likes))` → 3.0-5.0 | Beğeni sayısı popülerlik ölçüsü; log + yüzdelik, aşırı popüler birkaç kombinin ölçeği bozmasını engeller |
| Sahte kombin (her parça aynı kategoriden başka kombinin parçasıyla değişir) | 1.0 | Kategori korunduğu için model "üst+alt+ayakkabı var mı" gibi kolay ipucuna dayanamaz, renk/stil uyumunu öğrenmek zorunda |

İki alternatif (raporda tartışılabilir):
- **İkili sınıflandırma:** 1 = gerçek, 0 = sahte; BCE kaybı, metrik AUC. Daha basit ama 0-5 puan vermez.
- **Sıralama (ranking):** aynı kombinin gerçek ve bozuk hâli çift olarak verilir, gerçeğin puanı yüksek olmalı (margin ranking loss). Daha "doğru" ama kod değişikliği ister.

Önerimiz mevcut kodla uyumlu olan **regresyon** (Smooth L1), test olarak ek olarak Maryland
Polyvore'un hazır uyumluluk listesinde **AUC** raporlamak.

### 1.2 Colab'da bir haftada eğitim

- Kolaj: her kombinden en fazla 4 parça, 2×2 beyaz zeminli 448×448 görsel (script yapıyor).
- Boyut: 8.000 train kombin → 16.000 görsel; 1.500 val kombin → 3.000 görsel. T4 GPU'da
  EfficientNet-B0 ile bir epoch birkaç dakika sürer; 10-15 epoch bir oturumda biter.
- Kolajları bir kez üretip **Google Drive'a** kaydedin, Colab oturumu kapanınca kaybolmasın.
- Dikkat: renk paleti çıkarımı (`models/color.py`) beyaz zemini de bir renk sayabilir. Deney 1
  (sadece renk kuralları) sonuçları kötü çıkarsa nedeni bu olabilir; raporda belirtin ya da
  paletten çok açık pikselleri atın.

---

## 2. Parçaların marka ve mağazasını bulma

### 2.1 Yaklaşımlar

| Yaklaşım | Nasıl çalışır | Artı | Eksi | Karar |
|---|---|---|---|---|
| **A. ImageNet ResNet50 embedding** (mevcut plan) | Kırpılmış parçanın 2048-d özelliği, katalogla kosinüs benzerliği | Kod hazır, eğitim yok, CNN | Moda için özel değil, renk/desen ayrımı orta | **Ana yöntem** |
| **B. CLIP sıfır-atış** (OpenAI CLIP RN50, `open_clip`) | Görsel ve metin aynı uzayda; hem görsel-görsel arama hem "siyah deri ceket" gibi metinle kategori filtresi | Eğitimsiz, genelde A'dan iyi; omurgası ResNet50 = CNN | Ek paket, model indirme (~250 MB) | **Ek deney (öneri)** |
| C. Marqo-FashionCLIP | Moda verisiyle ince ayarlanmış CLIP (ViT-B-16), Apache-2.0 | Modada en iyi hazır sonuçlardan | ViT, CNN değil; ders şartına göre sadece karşılaştırma | Zaman kalırsa / gelecek çalışma |
| D. Triplet ile eğitilmiş EmbeddingNet (DeepFashion2 / Consumer-to-Shop) | Sokak fotoğrafı ↔ mağaza görseli çiftleriyle metrik öğrenme | Literatürün asıl yöntemi | Veri için form + büyük indirme, 1 haftaya sığmaz | Gelecek çalışma |
| E. Hazır API (Google Lens benzeri) | Görseli dış servise gönder, web'deki benzer ürünleri al | Tüm internette arar | Ücretli, model sizin değil, kişisel fotoğraf dışarı gider | Kullanmayın |

**Değerlendirme (Recall@k):** ~100 ürünlük katalog için, aynı ürünlerin 20-30 "gerçek hayat"
fotoğrafını çekin veya bulun (ürün sayfasındaki model fotoğrafları da olur). Her sorgu için doğru
ürün ilk 1'de / ilk 5'te mi? A ↔ B karşılaştırması raporda 4. deney olur.

CLIP RN50 ile örnek (Colab):
```python
import open_clip, torch
model, _, preprocess = open_clip.create_model_and_transforms("RN50", pretrained="openai")
img = preprocess(pil_image).unsqueeze(0)
with torch.no_grad():
    v = model.encode_image(img); v = v / v.norm(dim=-1, keepdim=True)   # katalog/sorgu vektörü
```

### 2.2 Katalog toplama ve hukuki sınırlar

- **Elle toplayın:** 3-5 mağaza, ~100 ürün; her ürün için `id, store, name, category, url, image`.
  Biçim `ml/data/catalog_sample.csv` ile aynı.
- **Toplu otomatik kazıma (scraping) yapmayın.** Mağazaların kullanım koşulları genelde robotla
  veri çekmeyi yasaklar; ürün fotoğrafları da telif hakkıyla korunur. Bot yazmadan önce sitenin
  kullanım koşullarını ve `robots.txt` dosyasını mutlaka okuyun.
- Görselleri sadece model indeksini üretmek için kullanın, **repo'ya koymayın ve herkese açık
  yayımlamayın**; uygulamada mağaza adı + link gösterin, kullanıcı ürünü mağazanın kendi
  sayfasında görsün.
- Raporda şöyle yazın: "Eğitim/değerlendirme amaçlı, ticari olmayan, elle toplanmış küçük katalog."
- Bu bir hukuki görüş değildir; ders projesi kapsamı için makul bir sınırdır. Uygulama ileride
  yayımlanırsa mağazaların ortaklık (affiliate) programları veya resmi ürün akışları (feed)
  kullanılmalı.

### 2.3 Google Lens benzeri seçenekler (bilgi için)

| Seçenek | Durum |
|---|---|
| Google Cloud Vision **Product Search** | Kendi kataloğunuzda arama yapar; ilk 1.000 sorgu ücretsiz, sonra 1.000 görsel başına 4,50 $. Google dokümanına göre **bakım modunda**, yerine Vision Warehouse öneriliyor. |
| Google Cloud Vision **Web Detection** | Görselin web'de geçtiği sayfaları/benzerlerini döndürür; kart bilgisi gerekir. |
| SerpApi Google Lens API | Google Lens sonuçlarını JSON verir, ücretli (sınırlı ücretsiz deneme kotası; güncel sayı için fiyat sayfasına bakın). |
| Uygulamada "Lens'te ara" bağlantısı | Kod gerektirmez, ücretsiz; sonuç kullanıcının telefonunda açılır. Demo için yeterli. |

Ders açısından bunlar "sizin modeliniz" değildir; raporda sadece "ileride" olarak anılabilir.

---

## 3. Neden CNN (rapora girecek gerekçe, kısa)

- Girdi bir görüntü; desen, doku, renk geçişi ve siluet **yerel piksel örüntüleri**dir, evrişim
  katmanları tam bunu öğrenir (kenar → doku → parça hiyerarşisi).
- **Ağırlık paylaşımı ve öteleme değişmezliği:** kıyafet kolajın neresinde olursa olsun aynı filtre tanır,
  parametre sayısı MLP'ye göre çok azdır.
- **Az veriyle transfer öğrenme:** ImageNet ön-eğitimli EfficientNet-B0 (~5,3 M parametre)
  ~16.000 görselle ince ayara uygun; ViT benzeri modeller çok daha fazla veri ister.
- **EfficientNet-B0 seçimi:** ResNet50'den (~25 M parametre) yaklaşık 5 kat küçük, ImageNet'te
  benzer doğruluk; Colab T4'te hızlı eğitim ve FastAPI servisinde CPU'da hızlı çalışma.
- RNN/LSTM ardışık veri içindir; burada zaman ekseni yok.

---

## 4. Rüya için gün gün plan

| Gün | Yapılacak | Bitti sayılır |
|---|---|---|
| **Çar 9 Ara** | `github.com/xthan/polyvore-dataset` → `polyvore.tar.gz` (JSON'lar) indir. Kaggle'dan `maryland-polyvore-images` görsellerini Drive'a indir. Colab defteri aç, repo'yu klonla | JSON'lar ve `images/<set_id>/<index>.jpg` Drive'da |
| **Per 10 Ara** | `prepare_polyvore.py` ile train (8.000) ve val (1.500) CSV + kolajları üret. Deney 1 (sadece renk + trend, eğitim yok) skorlarını hesapla | `outfit_scores_train/val.csv` hazır, deney 1 MAE/Spearman yazıldı |
| **Cum 11 Ara** | Deney 2: `--freeze-epochs` = epoch sayısı (omurga hep donuk). Deney 3: varsayılan (3 epoch donuk + ince ayar). Kayıp grafiklerini kaydet. `outfit_scorer.pt` → Drive | 3 satırlık deney tablosu dolu |
| **Cmt 12 Ara** | Katalog: 3-5 mağazadan ~100 ürün (elle). `build_catalog_index --imagenet`. 20-30 sorgu fotoğrafıyla Recall@1/@5. Zaman kalırsa CLIP RN50 ile aynısı (deney 4) | `catalog_index.npz` hazır, Recall tablosu |
| **Paz 13 Ara** | FastAPI servisini ağırlıklarla çalıştır, `/analyze-image` ile 10 fotoğraf dene. Uygulamadaki 30-50 gerçek kombini ikiniz puanlayın, model bunlarda test edilsin | Servis çalışıyor, gerçek fotoğraf sonuçları var |
| **Pzt 14 Ara** | Rapor: veri seti ve etiket türetme (Bölüm 1.1), CNN gerekçesi (Bölüm 3), deney tabloları, sınırlılıklar (alan farkı, küçük katalog) | Rapor taslağı tamam |
| **Sal 15 Ara** | Teslim | |

**B planı:** Kaggle görsellerinin indirilmesi takılırsa Hugging Face'teki `owj0421/polyvore`
kopyası (görseller parquet içinde) kullanılabilir; ama likes alanı yoksa hedef ikili
(gerçek = 4.0, sahte = 1.0) yapılır ve raporda belirtilir.

**Raporda olması gereken deney tablosu (önerilen):**

| # | Yöntem | Val MAE | Val Spearman | Uyumluluk AUC | Gerçek fotoğraf MAE |
|---|---|---|---|---|---|
| 1 | Renk + trend kuralları (eğitimsiz) | | | | |
| 2 | EfficientNet-B0, omurga donuk | | | | |
| 3 | EfficientNet-B0 ince ayar + renk/trend | | | | |
| 4 (ops.) | Mağaza eşleştirme: ResNet50 ↔ CLIP RN50 (Recall@1, @5) | | | | |

---

## 5. Kaynaklar

- Maryland Polyvore (likes, uyumluluk, FITB): https://github.com/xthan/polyvore-dataset
- Han vd. 2017, *Learning Fashion Compatibility with Bidirectional LSTMs*: https://arxiv.org/abs/1707.05691
- Polyvore Outfits boyutları: https://outfit-datasets.readthedocs.io/en/latest/polyvore_outfits.html
- Vasileva vd. 2018, *Learning Type-Aware Embeddings for Fashion Compatibility*: https://openaccess.thecvf.com/content_ECCV_2018/papers/Mariya_Vasileva_Learning_Type-Aware_Embeddings_ECCV_2018_paper.pdf
- Polyvore Hugging Face kopyası: https://huggingface.co/datasets/owj0421/polyvore
- IQON3000: https://outfit-datasets.readthedocs.io/en/latest/iqon_3000.html
- Fashion144k / Simo-Serra vd. 2015: https://openaccess.thecvf.com/content_cvpr_2015/html/Simo-Serra_Neuroaesthetics_in_Fashion_2015_CVPR_paper.html
- DeepFashion2 (form + şifre, 873K tüketici-mağaza çifti): https://github.com/switchablenorms/DeepFashion2 · makale: https://arxiv.org/abs/1901.07973
- DeepFashion Consumer-to-Shop: https://mmlab.ie.cuhk.edu.hk/projects/DeepFashion/Consumer2ShopRetrieval.html
- Marqo-FashionCLIP: https://huggingface.co/Marqo/marqo-fashionCLIP
- FashionCLIP: https://huggingface.co/patrickjohncyh/fashion-clip
- Google Vision Product Search fiyat: https://cloud.google.com/vision/product-search/pricing · bakım modu notu: https://docs.cloud.google.com/vision/product-search/docs
- SerpApi fiyatlandırma: https://serpapi.com/pricing
