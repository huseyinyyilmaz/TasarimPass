# GitHub Repo Dosyaları

## Verilecek Dosyalar

GitHub reposunda **sadece şu dosyalar** olmalı:

### Zorunlu Dosyalar

| Dosya | Açıklama | Boyut |
|-------|----------|-------|
| `server.js` | Ana sunucu kodu | ~11 KB |
| `package.json` | NPM bağımlılıkları | ~1 KB |
| `stack.yml` | Docker/Portainer için | ~1 KB |
| `README.md` | Kurulum talimatları | ~3 KB |
| `.gitignore` | Git ignore listesi | ~1 KB |
| `LICENSE` | Lisans dosyası (MIT) | ~1 KB |

### Toplam
- **6 dosya**
- **~17 KB**

---

## Verilmeyecek Dosyalar (Özel/Gereksiz)

```
❌ node_modules/          → npm install ile indirilir
❌ data/                  → Veritabanı (sıfırdan oluşur)
❌ *.db, *.sqlite         → Veritabanı dosyaları
❌ archive/               → Eski yedekler
❌ *.b64, *.txt           → Geçici/base64 dosyalar
❌ server_*.js            → Yedek sunucu dosyaları
❌ portainer-stack-*.yml  → Eski stack versiyonları
❌ docker-compose*.yml    → Eski compose dosyaları
❌ deploy*.sh             → Özel deploy scriptleri
❌ UPDATE_GUIDE.md        → Dahili güncelleme notları
❌ package-lock.json      → NPM kendisi oluşturur
```

---

## Hızlı Kurulum Komutları

### Repo Oluştur
```bash
mkdir kasa-api
cd kasa-api
git init
```

### Dosyaları Ekle
```bash
git add server.js package.json stack.yml README.md .gitignore LICENSE
git commit -m "Initial commit"
git push origin main
```

---

## Kullanıcı İçin README Özeti

README.md'de şu bilgiler olmalı:

1. **Windows Kurulum** (tek komut)
   ```powershell
   npm install && npm start
   ```

2. **Linux Kurulum** (Docker)
   ```bash
   docker compose -f stack.yml up -d
   ```

3. **IP Bulma** komutları
4. **Güvenlik Duvarı** ayarları

---

## stack.yml İçeriği

GitHub'daki `stack.yml` şu içeriğe sahip olmalı:

```yaml
version: '3.8'
services:
  kasa-api:
    image: node:22-slim
    container_name: kasa-api
    working_dir: /app
    ports:
      - "3000:3000"
    volumes:
      - kasa_data:/app/data
    environment:
      - PORT=3000
      - HOST=0.0.0.0
    restart: unless-stopped
    command:
      - sh
      - -c
      - |
        # [server.js buraya gömülü]
        node /app/server.js

volumes:
  kasa_data:
```

**Not:** `server.js` içeriğini YAML içine gömülü olarak verebilirsiniz (tek dosya çözümü).
