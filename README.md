# Kombin

## Proje tanımı

Kombin, kullanıcıların kombinlerini paylaştığı ve birbirinin kombinlerini puanladığı bir mobil uygulamadır. Uygulama Flutter ile yazıldı, giriş ve veriler için Firebase kullanıyor. Yanında Python (FastAPI ve PyTorch) ile yazılmış bir yapay zekâ servisi var. Bu servis kombin fotoğrafını inceleyip uyumunu 1-5 arası puanlıyor.

Mobil Programlama ve Derin Öğrenme derslerinin ortak projesidir.
Ekip: Zeynep Tuğba Kurt, Rüya Taştan

Uygulamada yapılabilenler:

- Kullanıcı adı ve şifreyle kayıt olma, giriş yapma
- Kombin paylaşma (fotoğraf, parçalar, mağaza ve link bilgisi)
- Keşfet ve Takip akışları, arama
- Yarım yıldızlı 5 üzerinden puanlama
- Yorum yapma, yoruma yanıt verme, yorum beğenme
- Takip etme, takipçi ve takip listeleri
- Mesajlaşma ve arkadaşa kombin gönderme
- Bildirimler
- Kombin kaydetme ve koleksiyon oluşturma
- Profil fotoğrafı ve biyografi
- AI analizi: uyum puanı, renk paleti, renk uyumu, desen ve trend uyumu

### Klasör yapısı

```
mobile/    Flutter uygulaması
ml/        AI servisi, modeller ve eğitim kodları
firebase/  Firestore kuralları, indeksler ve veri şeması
tools/     Test verisi yükleme ve silme scriptleri
docs/      Araştırma notları
```

Model eğitimi Google Colab'da `ml/notebooks/kombin_colab.ipynb` defteriyle yapıldı. Deney sonuçları `ml/results/` klasöründe.

## Kurulum

Bu adımlar her bilgisayarda bir kez yapılır.

### 1. Gerekli programlar

- Flutter SDK 3.50 veya üzeri: https://docs.flutter.dev/get-started/install
- Python 3.11 veya üzeri: https://www.python.org/downloads/
- Google Chrome

### 2. Paketlerin kurulması

Mac'te `kurulum_mac.command`, Windows'ta `kurulum_windows.bat` dosyasını açın. Python ortamını ve Flutter paketlerini kurar, internet hızına göre 5-15 dakika sürebilir. Mac dosyayı açmazsa sağ tıklayıp Aç deyin.

Elle kurmak için:

```bash
cd ml
python3 -m venv .venv              # Windows: python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt

cd ../mobile
flutter pub get
```

### 3. Model ağırlıkları

`outfit_scorer.pt` ve `pattern_classifier.pt` dosyaları `ml/weights/` klasöründe olmalı. Büyük oldukları için GitHub'da yoklar, projeyi GitHub'dan indirdiyseniz ekipten alıp bu klasöre koyun. Ağırlıklar yoksa servis yine çalışır ama puanı basit bir formülle hesaplar.

### 4. Firebase anahtarı

Uygulamanın Firebase ayarları projede hazır. AI servisinin sonuçları Firebase'e yazabilmesi için ayrıca bir hizmet hesabı anahtarı gerekir. Herkes kendi anahtarını oluşturur:

1. Proje sahibi (Zeynep) sizi Firebase projesine Düzenleyici olarak ekler.
2. https://console.firebase.google.com adresinde projeyi açın.
3. Proje ayarları > Hizmet hesapları > Yeni özel anahtar oluştur deyin.
4. İnen `.json` dosyasını Masaüstü'nde `gizli` adlı bir klasöre koyun. Başlatma dosyaları anahtarı orada bulur.

Bu dosyayı proje klasörüne koymayın, GitHub'a yüklemeyin ve kimseyle paylaşmayın.

## Çalıştırma

Mac'te `baslat_mac.command`, Windows'ta `baslat_windows.bat` dosyasını açın. Önce AI servisi, sonra derin öğrenme demosu ve Chrome'da uygulama açılır. İlk açılış 1-2 dakika sürebilir.

Elle çalıştırmak için her parçaya ayrı bir terminal açın.

AI servisi:

```bash
cd ml
source .venv/bin/activate
export GOOGLE_APPLICATION_CREDENTIALS=~/Desktop/gizli/ANAHTAR.json
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

Windows'ta ikinci ve üçüncü satırın yerine:

```bat
.venv\Scripts\activate
set GOOGLE_APPLICATION_CREDENTIALS=%USERPROFILE%\Desktop\gizli\ANAHTAR.json
```

Uygulama:

```bash
cd mobile
flutter run -d chrome --web-port 5050
```

http://localhost:8000/health adresinde `firebase` ve `scorer` değerleri `true` ise AI servisi hazırdır. `detector` ve `catalog` değerlerinin `false` olması normaldir.

### Derin öğrenme demosu (Gradio)

Modeli uygulamaya girmeden denemek için basit bir web sayfasıdır. Fotoğraf yüklenir, "Analiz et" denince uyum puanı, renk paleti, renk uyumu, trend uyumu ve desen gösterilir. Başlatma dosyası bunu da http://localhost:7860 adresinde açar. Elle açmak için:

```bash
cd ml
source .venv/bin/activate          # Windows: .venv\Scripts\activate
python demo_gradio.py
```

### Telefondan açma

Telefon ve bilgisayar aynı Wi-Fi'ye bağlı olmalı. AI servisi açıkken uygulamayı şu komutla başlatın:

```bash
cd mobile
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 5050 --release
```

Sonra telefonun tarayıcısında `http://BILGISAYAR_IP:5050` adresini açın. IP adresini Mac'te `ipconfig getifaddr en0`, Windows'ta `ipconfig` komutuyla öğrenebilirsiniz.

### Testler

```bash
cd mobile
flutter test
```

### Sık karşılaşılan sorunlar

- AI puanı gelmiyor: `/health` sayfasında `firebase` değeri `false` ise anahtar bulunamamıştır, kurulumun 4. adımına bakın.
- `/health` açılmıyor: AI servisi kapalıdır, yeniden başlatın.
- `address already in use`: Eski servis açık kalmıştır, eski terminali kapatın.
- `flutter: command not found`: Flutter kurulu değildir ya da PATH'e eklenmemiştir.

## Test hesapları

Bu hesaplar sadece deneme içindir.

| Kullanıcı adı | Şifre |
|---|---|
| test_ayse | test1234 |
| test_elif | test1234 |
| test_deniz | test1234 |

Kodların yazımında Claude'dan destek alınmıştır.
