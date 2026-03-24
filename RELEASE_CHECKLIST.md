# Release Checklist

## Genel

- [ ] `flutter analyze` temiz
- [ ] `flutter test` tum testler gecti
- [ ] `API_BASE_URL` release icin `https://` ile basliyor
- [ ] Gerekirse `APP_AES_KEY_B64` release ortamina eklendi (32-byte key base64)

## Android

- [ ] `android/gradle.properties` icinde veya build komutunda dogru `APP_ID` kullaniliyor
- [ ] Release signing degerleri ayarlandi:
  - `android/key.properties` veya
  - env vars: `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_FILE`, `ANDROID_STORE_PASSWORD`
- [ ] `android/app/build.gradle.kts` release build debug imzaya dusmuyor
- [ ] Build: `flutter build appbundle --release --dart-define=API_BASE_URL=https://...`

## iOS

- [ ] `ios/Flutter/Debug.xcconfig` ve `ios/Flutter/Release.xcconfig` icinde `APP_BUNDLE_ID` dogru
- [ ] Signing & Capabilities Xcode tarafinda provisioning profile ile eslesti
- [ ] ATS politikasi korundu (`NSAllowsArbitraryLoads=false`)
- [ ] Build/archive TestFlight oncesi cihazda dogrulandi

## Uygulama Guvenlik Kontrolleri

- [ ] Biyometrik kilit acilis ve arka plan-donus senaryolarinda calisiyor
- [ ] Master parola degistirme/sifirlama sonrasi bekleyen offline kuyruk temizleniyor
- [ ] Offline ekleme + tekrar online olunca senkron calisiyor
- [ ] Pano 30 saniye sonunda temizleniyor
