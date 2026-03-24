# ZimaOS Deployment Rehberi

## 📋 Özet

Bu rehber, TasarımPass uygulamasını ZimaOS sunucunuza kurmanız için adım adım talimatları içerir.

## 🏗️ Mimari

```
┌─────────────────┐      HTTP      ┌──────────────────┐
│  Flutter App    │ ◄────────────► │   Kasa API       │
│  (Android/iOS)  │   (WiFi/LAN)   │  (ZimaOS Docker) │
└─────────────────┘                └──────────────────┘
                                            │
                                            ▼
                                    ┌───────────────┐
                                    │  SQLite DB    │
                                    │  (Persistent) │
                                    └───────────────┘
```

## 🚀 API Deployment (ZimaOS)

### 1. Portainer Stack ile Kurulum

Portainer'a giriş yapın ve **Stacks** > **Add stack** seçeneğine tıklayın:

```yaml
version: "3.8"

services:
  kasa-api:
    build:
      context: https://github.com/kullaniciadi/kisisel_kasa.git#master:kasa-api
      dockerfile: Dockerfile
    image: kasa-api:latest
    container_name: kasa-api
    environment:
      - PORT=3000
      - HOST=0.0.0.0
      - DB_PATH=/app/data/tasarimpass.db
    ports:
      - "3000:3000"
    volumes:
      - kasa_api_data:/app/data
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost:3000/health"]
      interval: 30s
      timeout: 5s
      start_period: 10s
      retries: 3

volumes:
  kasa_api_data:
    driver: local
```

### 2. Manuel Kurulum (Docker)

```bash
# Repo'yu klonlayın
git clone <repo-url>
cd kisisel_kasa/kasa-api

# Image'ı build edin
docker build -t kasa-api:latest .

# Container'ı çalıştırın
docker run -d \
  --name kasa-api \
  -p 3000:3000 \
  -v kasa_api_data:/app/data \
  --restart unless-stopped \
  kasa-api:latest
```

### 3. CasaOS Uygulama Mağazası (Alternatif)

`kasa-api/casaos-app.json` dosyasını CasaOS App Store'a import edebilirsiniz.

## 📱 Flutter App Ayarları

### Android (`android/app/src/main/AndroidManifest.xml`)

Network izni ekleyin:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
```

### iOS (`ios/Runner/Info.plist`)

Local network erişimi için:

```xml
<key>NSLocalNetworkUsageDescription</key>
<string>This app needs to access your local network to connect to your password vault.</string>
<key>NSBonjourServices</key>
<array>
  <string>_http._tcp</string>
</array>
```

### API URL Ayarı

`lib/main.dart` dosyasında `baseUrl` değerini ZimaOS IP'nizle değiştirin:

```dart
const String baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://192.168.1.131:3000', // ZimaOS IP'niz
);
```

Build zamanında environment variable olarak da geçebilirsiniz:

```bash
flutter build apk --dart-define=API_BASE_URL=http://192.168.1.100:3000
```

## 🔒 Güvenlik Notları

1. **CORS**: API sadece local network (192.168.x.x) ve localhost'tan gelen istekleri kabul eder
2. **Rate Limiting**: 15 dakikada 100 istek, yazma işlemleri için dakikada 10 istek
3. **Backup**: `/backup/export` endpoint'i ile düzenli yedek alın
4. **Volume**: Veritabanı Docker volume'da saklanır, container silinse bile veriler korunur

## 🔄 Güncelleme

### API Güncelleme

```bash
# Yeni image pull/build
docker pull kasa-api:latest  # veya rebuild

# Container'ı yeniden başlatın
docker stop kasa-api
docker rm kasa-api
docker run -d ... # yukarıdaki komut
```

Portainer'da: Stack > Editor > Update the stack

### App Güncelleme

```bash
flutter build apk --release
# veya
flutter build ios --release
```

## 🐛 Sorun Giderme

### API'ye Erişilemiyor

```bash
# Container sağlık kontrolü
docker ps
docker logs kasa-api

# Network kontrolü
curl http://ZIM_OS_IP:3000/health
```

### CORS Hatası

Flutter app ve API aynı network'te olduğundan emin olun. Farklı VLAN veya guest network olmamalı.

### Veritabanı Sorunları

```bash
# Volume içeriğini kontrol edin
docker volume inspect kasa_api_data

# Backup alın
curl http://ZIM_OS_IP:3000/backup/export > backup.json
```

## 📊 API Endpoint'leri

| Endpoint | Method | Açıklama |
|----------|--------|----------|
| `/health` | GET | Sağlık kontrolü |
| `/passwords` | GET | Şifreleri listele |
| `/passwords` | POST | Yeni şifre ekle |
| `/passwords/:id` | PUT | Şifre güncelle |
| `/passwords/:id` | DELETE | Şifreyi çöp kutusuna taşı |
| `/trash` | GET | Çöp kutusunu listele |
| `/trash/:id/restore` | POST | Şifreyi geri yükle |
| `/trash/:id/permanent` | DELETE | Kalıcı sil |
| `/backup/export` | GET | Yedek al (JSON) |
| `/backup/import` | POST | Yedek yükle |
| `/stats` | GET | İstatistikler |

## 📞 Destek

Sorun yaşarsanız:
1. Container loglarını kontrol edin: `docker logs kasa-api`
2. Health endpoint'ini test edin: `curl http://IP:3000/health`
3. Flutter debug modunda çalıştırın ve network isteklerini izleyin
