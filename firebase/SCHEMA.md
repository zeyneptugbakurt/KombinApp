# Firestore veri şeması

Firebase'i seçme nedenimiz: Flutter ile resmi paketleri var, sunucu yazmadan
giriş (Auth), veritabanı (Firestore) ve fotoğraf depolama (Storage) hazır geliyor,
ücretsiz Spark planı ders projesi için yeterli. Firestore NoSQL (doküman tabanlı)
olduğu için tablo/ilişki yerine **koleksiyon → doküman → alt koleksiyon** yapısı kullanıyoruz.

```
users/{uid}
  displayName: string
  photoUrl: string | null
  createdAt: timestamp
  ├── saved/{outfitId}            savedAt: timestamp
  └── collections/{collectionId}  name, outfitIds: string[], coverUrl, createdAt

outfits/{outfitId}
  ownerId, ownerName: string
  imageUrl, imagePath: string           (Storage: outfits/{uid}/{outfitId}.jpg)
  description: string
  tags: string[]
  items: [                               (isteğe bağlı mağaza bilgisi)
    { category, name, storeName?, link?, source: 'user'|'ai', confidence? }
  ]
  ratingSum: number, ratingCount: int    (ortalama = ratingSum / ratingCount)
  commentCount: int, saveCount: int
  aiStatus: 'pending' | 'done' | 'error'
  ai: {                                  (ML servisi yazar)
    score: 0-5, colorHarmony: 0-1, trend: 0-1,
    palette: ['#E9A7B8', ...], notes: string[], modelVersion, analyzedAt
  } | null
  createdAt: timestamp
  ├── ratings/{uid}      value: 0.5..5 (0.5 adım), updatedAt
  └── comments/{id}      userId, userName, text, createdAt

catalog/{productId}      (mağaza eşleştirme için ürün kataloğu, ML ekibi doldurur)
  store, name, category, url, imageUrl, color
```

## Tasarım kararları

- **Puan alt koleksiyonda, toplam üst dokümanda.** Akışta her kart için tüm puanları
  okumak pahalı olur. Kişi başı tek puan `ratings/{uid}` ile garanti edilir; ortalama
  için `ratingSum` ve `ratingCount` transaction ile güncellenir.
- **Buçuklu puan** hem uygulamada (`HalfStarRating`) hem kurallarda (`value*2 % 1 == 0`)
  kontrol edilir.
- **Kişi kendi kombinine puan veremez** (kurallarda kontrol).
- **Parça listesi doküman içinde dizi**: bir kombinde 3-7 parça olur, ayrı koleksiyon gereksiz.
- **Kaydetme ve koleksiyon farklı şeyler**: kaydetme = başkasının kombinini yer imine
  eklemek; koleksiyon = kendi kategorilerin (Okul, Düğün...). Koleksiyona kaydedilmiş
  kombinler de eklenebilir.
