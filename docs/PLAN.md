# Kombin: Proje Planı (Mobil Programlama + Derin Öğrenme)

Ekip: Zeynep Tuğba Kurt, Rüya Taştan
Hazırlanma: 8 Aralık 2026

---

## 1. İki ders birleştirilebilir mi?

**Evet.** Mobil uygulama, derin öğrenme modelinin "uçtan uca uygulama" kısmını sağlıyor:
kullanıcı fotoğraf yüklüyor, model analiz ediyor, sonuç uygulamada görünüyor. Derin Öğrenme
koşullarındaki "ders içeriğindeki bir mimari + özgün problem + bilimsel gerekçe" şartı
CNN ile karşılanıyor.

Dikkat edilecek iki nokta:

1. **Hocalarınıza erkenden sorun.** Bazı hocalar aynı projenin iki derste teslim edilmesine
   izin vermez veya her derste ayrı katkı ister. Bu planda iki dersin teslimleri ayrışabiliyor:
   Mobil derse uygulama + Firebase; Derin Öğrenme dersine model, eğitim, deney sonuçları ve rapor.
2. **Kapsamı gerçekçi tutun.** "Kıyafetin hangi mağazadan alındığını bulmak" tüm internette
   arama yapmak demek değil. Ders kapsamında **sizin topladığınız küçük bir ürün kataloğunda**
   (ör. 3-5 mağazadan 300-1000 ürün) görsel benzerlik araması yapılacak. Raporda da böyle
   tanımlanmalı: "kataloğa dayalı görsel ürün eşleştirme".

---

## 2. Teknoloji kararları

| Katman | Seçim | Neden |
|---|---|---|
| Mobil | Flutter | Ekibin seçimi |
| Veritabanı | **Firebase Firestore** | Sunucu yazmadan çalışır, Flutter paketleri resmi, gerçek zamanlı güncelleme (yeni yorum/puan anında görünür), ücretsiz plan yeterli |
| Giriş | Firebase Auth (e-posta/şifre) | Hazır, güvenli |
| Fotoğraf | Firebase Storage | Firestore'la aynı güvenlik kuralları sistemi |
| AI servisi | Python + FastAPI + PyTorch | Model Python'da eğitiliyor, aynı kod servis olarak çalışıyor. Telefon modeli çalıştırmıyor, servise istek atıyor |

Veri şeması ve kurallar: [`firebase/SCHEMA.md`](../firebase/SCHEMA.md)

Mimari:

```
Flutter uygulaması ──(Auth, Firestore, Storage)──> Firebase
       │                                              ▲
       └─ POST /analyze {outfit_id} ──> FastAPI (ML) ─┘  sonucu outfits/{id}.ai alanına yazar
                                         ├─ YOLO (kıyafet tespiti, CNN)
                                         ├─ Renk paleti + uyum kuralları
                                         ├─ Trend uyumu (trends.json)
                                         ├─ OutfitScorer (EfficientNet CNN + özellik birleşimi)
                                         └─ EmbeddingNet (ResNet50 CNN) + katalog araması
```

---

## 3. Derin Öğrenme: problem tanımı ve CNN gerekçesi

**Problem:** Bir kombin fotoğrafından (1) kombinin estetik/moda uyumunu 0-5 arası
puanlamak, (2) renk uyumu ve sezon trendine uygunluğunu açıklamak, (3) kombindeki
parçalara görsel olarak en benzer mağaza ürünlerini bulmak.

**Neden CNN?**

- **Veri tipi görüntü.** Girdi ardışık veri (metin, zaman serisi) değil, 2 boyutlu piksel
  ızgarası. RNN/LSTM/GRU ardışık bağımlılıklar için tasarlanmıştır; burada zaman ekseni yok.
- **Yerel örüntüler önemli.** Desen (çizgi, çiçek, puantiye), doku (triko, denim) ve kenar/
  siluet bilgisi yerel piksel komşuluklarında bulunur. Evrişim (convolution) katmanları tam
  olarak bu yerel örüntüleri öğrenir; katmanlar derinleştikçe kenar → doku → parça → kıyafet
  hiyerarşisi oluşur.
- **Öteleme değişmezliği (translation invariance).** Kıyafet fotoğrafın neresinde olursa olsun
  aynı filtreler onu tanır. Ağırlık paylaşımı sayesinde parametre sayısı MLP'ye göre çok azdır.
  224×224×3'lük bir görüntüyü MLP'ye düz vektör olarak vermek ~150.000 girdi demek ve
  uzamsal yapıyı yok eder.
- **Transfer öğrenme ile az veriyle çalışır.** ImageNet'te ön-eğitilmiş EfficientNet-B0 /
  ResNet50 omurgaları genel görsel özellikleri zaten biliyor. Bizim veri setimiz küçük olacağı
  için sıfırdan eğitmek yerine ince ayar yapmak bilimsel olarak doğru tercih.
- **Metrik öğrenme için standart.** Ürün eşleştirme (sokak fotoğrafı → mağaza ürünü) literatürde
  CNN embedding + triplet loss ile çözülür (DeepFashion Consumer-to-Shop, DeepFashion2).
- **Transformer neden değil?** ViT gibi modeller iyi sonuç verir ama çok daha fazla veri ve
  hesap ister. Ders projesi ölçeğinde CNN daha verimli. Raporda "gelecek çalışma" olarak ViT
  ile karşılaştırma önerilebilir.

**Modeller (kodda `ml/models/networks.py`):**

| # | Model | Mimari | Görev | Kayıp | Metrik | Öncelik |
|---|---|---|---|---|---|---|
| 1 | OutfitScorer | EfficientNet-B0 + MLP başlık, renk/trend özellikleriyle birleşim (late fusion) | Regresyon (0-5 puan) | Smooth L1 | MAE, Spearman ρ | **Zorunlu** |
| 2 | EmbeddingNet | ResNet50 + 256-d projeksiyon | Metrik öğrenme | Triplet | Recall@1, Recall@5 | 1 haftada eğitimsiz (ImageNet özellikleri) |
| 3 | Kıyafet dedektörü | YOLO (DeepFashion2 ile ince ayar) | Nesne tespiti | YOLO kaybı | mAP@0.5 | Sonraya (şimdilik sezgisel bölgeleme) |
| 4 | PatternClassifier | EfficientNet-B0 | Desen sınıflandırma (7 sınıf) | Cross-entropy | Accuracy, F1 | Bonus |

Renk uyumu (k-means palet + renk çemberi kuralları) ve trend uyumu (CIE Lab Delta-E ile
yılın renklerine uzaklık) **derin öğrenme değil**; CNN'e ek özellik olarak veriliyor ve
kullanıcıya açıklama üretiyor. Raporda bu ayrımı açıkça yazın.

**Veri setleri (erişim ve lisans koşullarını kontrol edin):**

- *Puanlama:* Fashion144k (Chictopia, oy/beğeni sayısı olan kombin fotoğrafları,
  "Neuroaesthetics in Fashion", Simo-Serra vd. 2015) veya Polyvore Outfits (uyumluluk).
  Ek olarak uygulamanızdaki gerçek kullanıcı puanları ile ince ayar yapılabilir.
- *Ürün eşleştirme:* DeepFashion Consumer-to-Shop veya DeepFashion2. Kendi kataloğunuz için
  3-5 mağazadan elle görsel + link toplayın (sitelerin kullanım koşullarına uyun, toplu
  otomatik kazıma yapmayın).
- *Tespit:* DeepFashion2 (13 kıyafet sınıfı).
- *Trend:* Pantone 2026 rengi **Cloud Dancer**, 2027 rengi **Aqua Splash**. Diğer sezon
  renklerini moda raporlarından toplayıp `ml/data/trends.json` dosyasına kaynakla yazın.

**Deneyler (rapora koyulacak):**

1. Sadece renk kuralları (baseline) ↔ sadece CNN ↔ CNN + renk/trend birleşimi (ablation).
2. Omurga donuk ↔ ince ayarlı.
3. EfficientNet-B0 ↔ ResNet50 (opsiyonel).
4. Embedding: ImageNet özellikleri (eğitimsiz) ↔ triplet ile eğitilmiş; Recall@k karşılaştırması.

---

## 4. 1 haftalık kapsam (teslim: 15 Aralık 2026 Salı)

Süre 1 hafta olduğu için kapsam daraltıldı. Mobil tarafın kodu büyük ölçüde hazır;
asıl iş Firebase'i bağlamak, çalıştırmak ve hataları düzeltmek. Derin öğrenme tarafında
**tek bir CNN gerçekten eğitilecek** ve deneyleri raporlanacak.

| Bileşen | 1 haftada | Sonraya (raporda "gelecek çalışma") |
|---|---|---|
| OutfitScorer (EfficientNet-B0, transfer öğrenme) | **Eğitilecek** (Colab GPU, birkaç bin görsel yeterli) | Daha büyük veri, kullanıcı puanlarıyla ince ayar |
| Mağaza eşleştirme | ImageNet ön-eğitimli ResNet50 özellikleri + kosinüs benzerliği (**eğitimsiz**, `--imagenet`), ~100 ürünlük katalog | Triplet loss ile eğitim (`train_embedding.py` hazır) |
| Kıyafet tespiti | Sezgisel bölgeleme (üst / alt / ayakkabı) | YOLO + DeepFashion2 |
| Desen sınıflandırma | Yok | PatternClassifier |
| Renk uyumu + trend | Var (kod hazır) | Daha fazla trend kaynağı |

**Veri seti kararı (Gün 1'de verilmeli):** Fashion144k'ya erişim aynı gün mümkün değilse
beklemeyin. Hazır indirilebilen bir moda veri setinden (ör. Kaggle'daki Polyvore Outfits
türevleri) veya kendi etiketlediğiniz 500-1000 kombin fotoğrafından (iki kişi 1-5 arası
puanlar, ortalaması etiket olur) ilerleyin. Hangi yolu seçtiğinizi raporda gerekçelendirin.

**Deneyler (minimum 3 satırlık tablo):**
1. Sadece renk + trend kuralları (baseline, eğitim yok)
2. CNN (omurga donuk, sadece baş eğitildi)
3. CNN + renk/trend özellikleri, ince ayarlı

Her biri için val MAE ve Spearman ρ, ayrıca eğitim/doğrulama kayıp grafiği.

## 5. Gün gün plan ve görev paylaşımı

| Gün | Zeynep | Rüya |
|---|---|---|
| **Çar 9 Ara** | GitHub repo'yu aç, kodu yükle, Rüya'yı ekle. Firebase projesi, `flutterfire configure`, kuralları yükle. Uygulamayı ilk kez çalıştır | Puanlama veri setini seç ve indir, `outfit_scores_train/val.csv` dosyalarını hazırla. Colab defterini aç |
| **Per 10 Ara** | Giriş, yükleme, koleksiyon, profil ekranlarını telefonda test et, hataları düzelt | OutfitScorer eğitimi (deney 2 ve 3), baseline (deney 1) hesapla |
| **Cum 11 Ara** | Akış ve detay ekranı: puanlama, yorum, kaydetme testleri. 5-6 test hesabı ve 20-30 demo kombin yükle | Katalog: 3-5 mağazadan ~100 ürün görseli + link (`catalog.csv`), `build_catalog_index --imagenet` |
| **Cmt 12 Ara** | ML servisini yerelde çalıştırıp uygulamaya bağla (AI paneli, AI mağaza önerileri) | FastAPI servisini ağırlıklarla çalıştır, `/analyze-image` ile test, Firebase servis hesabı bağlantısı |
| **Paz 13 Ara** | Arayüz cilası, ekran görüntüleri, mobil ders dokümanı | Rapor: yöntem, CNN gerekçesi (PLAN.md Bölüm 3), deney tablosu ve grafikler |
| **Pzt 14 Ara** | Uçtan uca demo videosu (birlikte). Raporun giriş/sonuç kısmı (birlikte). `develop` → `main` PR, `v1.0` etiketi | ← birlikte |
| **Sal 15 Ara** | Teslim | Teslim |

İş bölümü özeti:
- **Zeynep:** Mobil uygulamanın tamamı (kod hazır; kurulum, test, düzeltme, demo verisi, entegrasyon).
- **Rüya:** Derin öğrenme tarafının tamamı (veri, eğitim, deneyler, katalog, servis).
- **Birlikte:** Rapor, demo videosu, sunum. Her iki derste de "ben şunu yaptım" diyebilmek için
  her biriniz diğerinin kısmından en az bir PR'ı inceleyip onaylasın.

**Risk ve B planı:**
- Eğitim yetişmezse: deney 1 + deney 2 (donuk omurga) bile geçerli bir CNN sonucudur.
- ML servisi telefondan erişilemezse: demo için emülatör + `10.0.2.2` kullanın.
- Hocalardan biri ortak teslime izin vermezse: aynı kodu iki ayrı rapor odağıyla teslim edin
  (mobil rapor = uygulama/mimari, DL rapor = model/deney).

## 6. GitHub çalışma düzeni

**Repo yapısı (monorepo):**
```
mobile/     Flutter uygulaması
ml/         Python ML servisi + eğitim kodları
firebase/   Kurallar, indeksler, şema
docs/       Plan, rapor taslakları, ekran görüntüleri
```

**Kurulum (bir kez):**
1. Biriniz GitHub'da **private** repo açsın (ör. `kombin-app`), diğerini *Settings →
   Collaborators* ile eklesin.
2. Bu klasörün içeriğini ilk commit olarak gönderin:
   ```bash
   cd kombin-app
   git init && git add . && git commit -m "Başlangıç iskeleti"
   git branch -M main
   git remote add origin https://github.com/<kullanici>/kombin-app.git
   git push -u origin main
   git checkout -b develop && git push -u origin develop
   ```
3. *Settings → Branches* altında `main` için kural: doğrudan push yok, PR + 1 onay zorunlu.
4. *Projects* sekmesinden bir pano açın: Yapılacak / Yapılıyor / İncelemede / Bitti.

**Dallar (branch):**
- `main`: her zaman çalışan, teslim edilebilir sürüm
- `develop`: birleşme dalı
- `feature/<konu>`: her iş için ayrı dal, ör. `feature/yukleme-ekrani`, `feature/outfit-scorer`

**Günlük akış:**
```bash
git checkout develop && git pull
git checkout -b feature/puanlama
# ... kod ...
git add . && git commit -m "Buçuklu yıldız puanlama eklendi"
git push -u origin feature/puanlama
# GitHub'da develop'a Pull Request aç, diğer kişiyi reviewer ekle
```

**Kurallar:**
- Her issue tek iş; etiketler: `mobil`, `dl`, `bug`, `doküman`. Her issue'ya sorumlu atayın.
- PR açıklamasına `Closes #12` yazın, issue kendiliğinden kapanır.
- Ekran değişikliklerinde PR'a ekran görüntüsü ekleyin.
- **Asla commit etmeyin:** servis hesabı JSON'u (`serviceAccount*.json`), model ağırlıkları
  (`*.pt`, büyük dosyalar), veri seti görselleri. `.gitignore` bunları dışlıyor. Ağırlıkları
  Google Drive'da paylaşın.
- Teslimden önce `develop` → `main` PR'ı ve `v1.0` etiketi (tag).

**İlk açılacak issue'lar (öneri):**

| # | Başlık | Etiket | Sorumlu |
|---|---|---|---|
| 1 | Firebase projesi ve flutterfire kurulumu | mobil | Zeynep |
| 2 | Giriş/kayıt ekranı | mobil | Zeynep |
| 3 | Akış ve kombin kartı | mobil | Zeynep |
| 4 | Kombin yükleme + parça/mağaza girişi | mobil | Zeynep |
| 5 | Detay: puanlama, yorum, kaydetme | mobil | Zeynep |
| 6 | Koleksiyonlar ve profil | mobil | Zeynep |
| 7 | AI servis entegrasyonu ve AI paneli | mobil | Zeynep |
| 8 | Puanlama veri seti ve CSV | dl | Rüya |
| 9 | OutfitScorer eğitimi ve 3 deney | dl | Rüya |
| 10 | Ürün kataloğu toplama | dl | Rüya |
| 11 | Katalog indeksi (--imagenet) ve FastAPI testi | dl | Rüya |
| 12 | Demo verisi (test hesapları, 20-30 kombin) | mobil | Zeynep |
| 13 | trends.json kaynaklı güncelleme | dl | Rüya |
| 14 | Rapor + demo videosu | doküman | Ortak |

---

## 7. Gelecek çalışma (raporda bahsedilebilir)

- Sayaçların (puan, yorum) Cloud Functions ile sunucu tarafında güncellenmesi
- Kişiselleştirilmiş akış (kullanıcının beğendiği renk/desenlere göre)
- ViT / CLIP ile karşılaştırma
- Kişi segmentasyonu ile arka planın renk paletinden tamamen çıkarılması
