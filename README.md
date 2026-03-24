# Kisisel Kasa (Flutter)

Kisisel Kasa, yerel olarak ve sunucuda sifreleri yonetmek icin gelistirilmis bir Flutter uygulamasidir.

## Mevcut Ozellikler

- Biyometrik kilit (parmak izi / yuz tanima)
- AES-256 ile sifreleme (master parola veya `APP_AES_KEY_B64`)
- Offline ekleme kuyrugu ve otomatik senkron
- Bekleyen kayit rozeti
- Rastgele sifre uretici ve gucluluk gostergesi
- Google favicon (`s2`) ile ikon cekme
- Panoyu 30 saniye sonra otomatik temizleme

## Gelistirme

1. Bagimliliklari kur:

```bash
flutter pub get
```

2. Analiz ve test:

```bash
flutter analyze
flutter test
```

3. Uygulamayi calistir (ornek):

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.131:3000
```

## Guvenlik Notlari

- Release modunda `API_BASE_URL` mutlaka `https://` olmalidir.
- `APP_AES_KEY_B64` kullanilacaksa 32-byte bir anahtarin base64 degeri verilmelidir.
- Master parola degisimi/sifirlamasi sonrasi bekleyen offline kuyruk temizlenir (eski anahtarla sifrelenmis veriyi korumak icin).
- Offline kuyrukta tekrar gonderimlerde `X-Request-Id` gonderilir; sunucu tarafi bu header'i idempotency icin degerlendirmelidir.

## Android Release Imzalama

`android/key.properties.example` dosyasini `android/key.properties` olarak kopyalayin ve degerleri doldurun.
Alternatif olarak CI/CD icin su env degiskenleri kullanilabilir:

- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_STORE_FILE`
- `ANDROID_STORE_PASSWORD`

Store build oncesi:

- `android/key.properties` mevcut olmali
- `storeFile` gercek keystore yolunu gostermeli
- Gercek package name (`applicationId`) kullanilmali (`APP_ID` ile override edilebilir)

Ornek build:

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.example.com
```

Not: `key.properties` yoksa gradle, sadece lokal release testi icin debug signing fallback kullanir.

## iOS Bundle ID

`ios/Flutter/Debug.xcconfig` ve `ios/Flutter/Release.xcconfig` dosyalarindaki
`APP_BUNDLE_ID` degerini production bundle id'niz ile guncelleyin.

## Release Kontrol Listesi

Tam release oncesi adimlar icin bkz: `RELEASE_CHECKLIST.md`.
