# Kombin

Kullanıcıların kombinlerini paylaştığı, başkalarının kombinlerini buçuklu 5 yıldızla
puanlayıp kaydettiği ve yorum yaptığı bir Flutter uygulaması. Yapay zekâ servisi kombinin
renk uyumunu ve trend uyumunu puanlar, mağaza bilgisi girilmemiş parçalar için benzer ürün
önerir.

Mobil Programlama + Derin Öğrenme ortak projesi. Ekip: Zeynep Tuğba Kurt, Rüya Taştan.

- Plan, CNN gerekçesi, görev paylaşımı, GitHub akışı: [`docs/PLAN.md`](docs/PLAN.md)
- Veri şeması: [`firebase/SCHEMA.md`](firebase/SCHEMA.md)
- Mobil kurulum: [`mobile/README.md`](mobile/README.md)
- ML servisi: [`ml/README.md`](ml/README.md)

```
mobile/    Flutter uygulaması (lib/ klasörü)
ml/        FastAPI servisi, PyTorch modelleri, eğitim kodları
firebase/  Firestore kuralları ve indeksler
tools/     Test verisi yükleme/silme scriptleri
docs/      Plan ve rapor
```
