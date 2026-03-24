# ZimaOS API Güncelleme Rehberi

## 🚀 Seçenek 1: Portainer Stack'i Güncelle (Önerilen)

### Adım 1: Stack'i Durdur
1. Portainer'a giriş yapın (http://192.168.1.131:9443)
2. Stacks > kasa-api'yi bulun
3. **Stop** butonuna tıklayın
4. **Editor** sekmesine gidin

### Adım 2: Yeni Stack İçeriği
`portainer-stack-v2.yml` dosyasının içeriğini kopyalayıp Editor'e yapıştırın.

### Adım 3: Güncelle
- **Update the stack** butonuna tıklayın
- Container otomatik başlayacaktır

---

## 🐳 Seçenek 2: Dockerfile ile Yeniden Kurulum (Daha Temiz)

### Adım 1: Eski Container'ı Durdur
```bash
# ZimaOS'ta terminal açın veya SSH ile bağlanın
docker stop kasa-api
docker rm kasa-api
```

### Adım 2: Yeni Image Build Edin
```bash
cd /path/to/kasa-api
docker build -t kasa-api:v2 .
```

### Adım 3: Yeni Container Başlatın
```bash
docker run -d \
  --name kasa-api \
  -p 3000:3000 \
  -v kasa_api_data:/app/data \
  --restart unless-stopped \
  --health-cmd="wget --quiet --tries=1 --spider http://localhost:3000/health || exit 1" \
  --health-interval=30s \
  kasa-api:v2
```

---

## ✅ Güncelleme Sonrası Kontrol

### API Sağlık Kontrolü
```bash
curl http://192.168.1.131:3000/health
```

### Yeni Endpoint'leri Test Edin
```bash
# İstatistikler
curl http://192.168.1.131:3000/stats

# Yedek alma (tarayıcıdan indirilebilir)
curl http://192.168.1.131:3000/backup/export
```

---

## 🔒 Yeni Güvenlik Özellikleri

### CORS Koruması
- Sadece local network (192.168.x.x) ve localhost'dan istek kabul edilir
- Diğer origin'ler otomatik reddedilir

### Rate Limiting
- **Genel**: 15 dakikada 100 istek
- **Yazma işlemleri**: Dakikada 10 istek

---

## ⚠️ Sorun Giderme

### Container Logları
```bash
docker logs kasa-api
```

### Veritabanı Kontrolü
```bash
# Volume içeriğini görüntüleyin
docker volume inspect kasa_api_data
```

### Manuel Yedek Alma
```bash
# Container içinden veritabanını kopyalayın
docker cp kasa-api:/app/data/tasarimpass.db ./backup-$(date +%Y%m%d).db
```

---

## 🔄 Rollback (Eski Versiyona Dönme)

Eğer yeni versiyonda sorun yaşarsanız:

```bash
# Yeni container'ı durdur
docker stop kasa-api
docker rm kasa-api

# Eski image ile geri dön (varsa)
docker run -d \
  --name kasa-api \
  -p 3000:3000 \
  -v kasa_api_data:/app/data \
  node:22-alpine \
  sh -c "npm install express cors && node /app/server.js"
```

**Not**: Veritabanı (`kasa_api_data` volume) korunur, veri kaybı olmaz.
