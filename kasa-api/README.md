# Kasa API

TasarimPass şifre yöneticisi için yerel API sunucusu.

## Özellikler

- 🔒 Yerel SQLite veritabanı (verileriniz sadece sizde)
- 🌐 CORS desteği (mobil uygulama bağlantısı)
- 🗑️ Çöp kutusu (soft delete)
- 🔄 REST API

## Hızlı Başlangıç

### Windows (Node.js)

1. **Node.js Kurun**
   ```powershell
   # PowerShell ile winget kullanarak
   winget install OpenJS.NodeJS
   # veya https://nodejs.org adresinden indirin
   ```

2. **Projeyi İndirin**
   ```powershell
   git clone https://github.com/kullaniciadi/kasa-api.git
   cd kasa-api
   ```

3. **Bağımlılıkları Yükleyin**
   ```powershell
   npm install
   ```

4. **Sunucuyu Başlatın**
   ```powershell
   npm start
   ```

5. **Test Edin**
   ```powershell
   curl http://localhost:3000/health
   # {"ok":true,"dbPath":"..."}
   ```

### Linux / Docker (Portainer)

1. **Portainer Stack Oluşturun**
   
   Portainer web arayüzünde:
   - Stacks → Add stack
   - Name: `kasa-api`
   - Web editor'a aşağıdaki YAML yapıştırın:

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
           cat > /app/server.js << 'EOF'
           // [server.js içeriği]
           EOF
           node /app/server.js

   volumes:
     kasa_data:
   ```

2. **Manuel Docker Compose**
   ```bash
   docker compose -f stack.yml up -d
   ```

## API Endpoints

| Method | Endpoint | Açıklama |
|--------|----------|----------|
| GET | `/health` | Sağlık kontrolü |
| GET | `/passwords` | Tüm şifreleri listele |
| GET | `/passwords?category=X` | Kategoriye göre listele |
| POST | `/passwords` | Yeni şifre ekle |
| PUT | `/passwords/:id` | Şifre güncelle |
| DELETE | `/passwords/:id` | Şifre sil (çöp kutusuna) |
| GET | `/trash` | Çöp kutusunu listele |
| POST | `/trash/:id/restore` | Geri yükle |
| DELETE | `/trash/:id/permanent` | Kalıcı sil |

## IP Adresinizi Bulun

### Windows
```powershell
ipconfig | findstr "IPv4"
```

### Linux
```bash
ip addr | grep "inet "
# veya
hostname -I
```

## Güvenlik Duvarı Ayarları

### Windows (PowerShell Yönetici)
```powershell
New-NetFirewallRule -DisplayName "Kasa API" -Direction Inbound -LocalPort 3000 -Protocol TCP -Action Allow
```

### Linux (UFW)
```bash
sudo ufw allow 3000/tcp
```

### Linux (Firewalld)
```bash
sudo firewall-cmd --add-port=3000/tcp --permanent
sudo firewall-cmd --reload
```

## Dosya Yapısı

```
kasa-api/
├── server.js          # Ana sunucu dosyası
├── package.json       # Bağımlılıklar
├── stack.yml          # Docker/Portainer için
└── README.md          # Bu dosya
```

## Gereksinimler

- Node.js 18+ (Windows)
- Docker + Docker Compose (Linux)
- 3000 portunun boş olması

## Mobil Uygulama Bağlantısı

Sunucu çalıştığında, TasarimPass uygulamasında:
1. Ayarlar → Sunucu Kurulumu
2. Bilgisayarınızın IP adresini girin (örn: `192.168.1.100`)
3. Port: `3000`
4. Bağlantıyı test edin

## Lisans

MIT
