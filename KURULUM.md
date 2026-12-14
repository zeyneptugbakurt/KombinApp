# Kombin uygulaması: kurulum ve çalıştırma rehberi

Bu rehber, projeyi yeni bir bilgisayarda (Mac veya Windows) sıfırdan çalıştırmak içindir.
Uygulama iki parçadan oluşur:

| Parça | Ne yapar | Adres |
|---|---|---|
| **AI servisi** (`ml/`) | Python + PyTorch. Kombin fotoğrafını puanlar, sonucu Firebase'e yazar | http://localhost:8000 |
| **Mobil uygulama** (`mobile/`) | Flutter. Chrome'da açılır, Firebase'e bağlanır | http://localhost:5050 |

Firebase bağlantı ayarları (`mobile/lib/firebase_options.dart`) projede hazır. Uygulama
aynı Firebase projesini (`kombin-76ef9`) kullanır, ayrıca bir şey yapmanız gerekmez.
Sadece AI servisinin Firebase'e yazabilmesi için **kendi gizli anahtarınız** gerekir (3. adım).

---

## 1. Gerekli programlar (bir kez)

| Program | Sürüm | Nereden |
|---|---|---|
| Flutter SDK | 3.50 veya daha yeni | https://docs.flutter.dev/get-started/install |
| Python | 3.11 veya 3.12 | https://www.python.org/downloads/ |
| Google Chrome | güncel | https://www.google.com/chrome/ |
| VS Code (önerilir) | güncel | https://code.visualstudio.com/ |

Kontrol için terminalde: `flutter --version` ve `python3 --version` (Windows'ta `python --version`).

## 2. Kurulum (bir kez)

Proje klasörünü (zip'ten çıkan `kombin-app`) Masaüstü'ne koyun.

- **Mac:** `kurulum_mac.command` dosyasına sağ tıklayıp **Aç** deyin.
  (Açılmazsa VS Code terminalinde: `bash kurulum_mac.command`)
- **Windows:** `kurulum_windows.bat` dosyasına çift tıklayın.

Bu adım Python ortamını (`ml/.venv`) kurar, kütüphaneleri ve Flutter paketlerini indirir.
İnternet hızına göre 5-15 dakika sürer.

Model ağırlıkları `ml/weights/` klasöründe hazırdır (`outfit_scorer.pt`, `pattern_classifier.pt`).
GitHub'dan indirdiyseniz bu klasör boş olur (dosyalar büyük olduğu için GitHub'a konmadı);
ağırlıkları ekip arkadaşınızdan alıp `ml/weights/` içine koyun.

## 3. Firebase gizli anahtarı (bir kez, herkes kendi anahtarını alır)

Anahtar dosyası **kimseyle paylaşılmaz ve projeye/GitHub'a konmaz.**

1. Proje sahibi (Zeynep) Firebase Console'da sizi projeye ekler:
   *Proje ayarları → Kullanıcılar ve izinler → Üye ekle* → e-postanız, rol: **Düzenleyici (Editor)**.
2. Siz https://console.firebase.google.com adresinde `kombin-76ef9` projesini açın.
3. *Proje ayarları (dişli) → Hizmet hesapları → Yeni özel anahtar oluştur* → **Anahtar oluştur**.
4. İnen `.json` dosyasını şu klasöre koyun (klasör yoksa oluşturun):
   - Mac: `Masaüstü/gizli/`
   - Windows: `Masaüstü\gizli\`

Başlatma dosyası anahtarı bu klasörde kendisi bulur.

## 4. Çalıştırma (her seferinde)

- **Mac:** `baslat_mac.command` dosyasına çift tıklayın (ilk seferde sağ tık → Aç).
- **Windows:** `baslat_windows.bat` dosyasına çift tıklayın.

Önce AI servisi açılır, sonra Chrome'da uygulama açılır (ilk derleme 1-2 dakika sürebilir).
Kapatmak için terminal penceresinde **q** tuşuna basın ya da pencereyi kapatın.

Elle çalıştırmak isterseniz iki ayrı terminalde:
```bash
# 1) AI servisi
cd ml
source .venv/bin/activate                 # Windows: .venv\Scripts\activate
export GOOGLE_APPLICATION_CREDENTIALS=~/Desktop/gizli/ANAHTAR.json   # Windows: set GOOGLE_APPLICATION_CREDENTIALS=%USERPROFILE%\Desktop\gizli\ANAHTAR.json
uvicorn app.main:app --host 127.0.0.1 --port 8000

# 2) Uygulama
cd mobile
flutter run -d chrome --web-port 5050
```

## 5. Çalıştığını kontrol etme

- http://localhost:8000/health → `"firebase": true` ve `"scorer": true` görünmeli.
  (`detector` ve `catalog` alanlarının `false` olması normaldir.)
- Uygulamada test hesabıyla giriş yapın (`docs/TEST_HESAPLARI.md`), bir kombin yükleyin,
  "AI ile analiz et" açık olsun. Birkaç saniye sonra detay sayfasında AI puanı görünür.

## Sık karşılaşılan sorunlar

| Belirti | Çözüm |
|---|---|
| AI puanı hiç gelmiyor | `/health` sayfasında `firebase: false` ise anahtar bulunamamıştır, 3. adımı kontrol edin |
| `/health` açılmıyor | AI servisi kapalı; başlatma dosyasını yeniden çalıştırın |
| `address already in use` | Eski bir servis açık kalmış; bilgisayarı yeniden başlatın ya da eski terminali kapatın |
| Mac "geliştirici doğrulanamadı" diyor | Dosyaya sağ tık → **Aç** → **Aç** |
| `flutter: command not found` | Flutter kurulu değil ya da PATH'e eklenmemiş (1. adım) |
