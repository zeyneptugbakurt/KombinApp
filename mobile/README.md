# Mobil uygulama kurulumu

Bu klasörde sadece `lib/` var; Android/iOS proje dosyalarını Flutter kendisi üretir.

## 1. Flutter projesini oluştur

```bash
cd mobile
flutter create --org com.kombin --project-name kombin --platforms android,ios .
```
(Mevcut `lib/` dosyaları korunur; `lib/main.dart` üzerine yazılırsa git ile geri al:
`git checkout -- lib/main.dart`)

## 2. Paketleri ekle (güncel sürümler otomatik seçilir)

```bash
flutter pub add firebase_core firebase_auth cloud_firestore firebase_storage \
  image_picker http url_launcher cached_network_image
```

## 3. Firebase'i bağla

1. https://console.firebase.google.com adresinde proje oluştur.
2. *Authentication → Sign-in method* → **E-posta/Şifre** aç.
3. *Firestore Database* ve *Storage* oluştur (bölge: `europe-west`).
4. Bilgisayarda:
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure      # lib/firebase_options.dart dosyasını üretir
   ```
5. Kuralları yükle (repo kökünde `firebase/` klasöründen):
   ```bash
   cd ../firebase
   firebase use --add          # projeni seç
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```

## 4. İzinler

**Android** `android/app/src/main/AndroidManifest.xml` (`<manifest>` içine):
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.CAMERA"/>
```
Geliştirmede yerel ML servisine `http://` ile bağlanmak için `<application>` etiketine
`android:usesCleartextTraffic="true"` ekle (yayın sürümünde kaldır).

**iOS** `ios/Runner/Info.plist`:
```xml
<key>NSCameraUsageDescription</key><string>Kombin fotoğrafı çekmek için</string>
<key>NSPhotoLibraryUsageDescription</key><string>Kombin fotoğrafı seçmek için</string>
```

## 5. Çalıştır

```bash
flutter run --dart-define=ML_API=http://10.0.2.2:8000   # Android emülatör
```

## Dosyalar

| Dosya | İçerik | Sorumlu |
|---|---|---|
| `theme/app_theme.dart` | Soft pembe/sarı tema | Zeynep |
| `screens/auth/` | Giriş/kayıt | Zeynep |
| `screens/upload/` | Kombin yükleme, parça + mağaza/link | Zeynep |
| `screens/collections/`, `screens/profile/` | Koleksiyonlar, profil, kaydedilenler | Zeynep |
| `screens/feed/`, `widgets/outfit_card.dart` | Akış | Zeynep |
| `screens/outfit/`, `widgets/half_star_rating.dart` | Detay, puan, yorum, AI paneli | Zeynep |
| `services/ai_service.dart` | ML servis çağrısı | Zeynep |
| `services/outfit_service.dart` | Firestore işlemleri | Zeynep |
