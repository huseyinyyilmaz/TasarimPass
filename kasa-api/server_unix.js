const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');
const { DatabaseSync } = require('node:sqlite');
const crypto = require('crypto');

const app = express();
app.use(express.json());

// ============================================
// CORS - Local network + Mobile Apps
// ============================================
const corsOptions = {
  origin: function (origin, callback) {
    // Mobil uygulamalar Origin header gondermez (null)
    if (!origin) return callback(null, true);
    
    const allowedPatterns = [
      /^http:\/\/192\.168\.\d+\.\d+(?::\d+)?$/,
      /^http:\/\/10\.\d+\.\d+\.\d+(?::\d+)?$/,
      /^http:\/\/172\.(?:1[6-9]|2[0-9]|3[01])\.\d+\.\d+(?::\d+)?$/,
      /^http:\/\/localhost(?::\d+)?$/,
      /^http:\/\/127\.0\.0\.1(?::\d+)?$/,
      /^http:\/\/.*\.local(?::\d+)?$/,
      /^https?:\/\/.*$/,  // Gelistirme icin tum HTTPS/HTTP
    ];
    
    if (allowedPatterns.some(pattern => pattern.test(origin))) {
      callback(null, true);
    } else {
      console.warn(`[CORS] Blocked: ${origin}`);
      callback(new Error('Not allowed by CORS'));
    }
  },
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'X-Request-Id', 'X-Device-Id'],
  credentials: false
};

app.use(cors(corsOptions));

// ============================================
// Basit Rate Limiting (Memory-based, ek modül yok)
// ============================================
const requestCounts = new Map();
const RATE_WINDOW = 15 * 60 * 1000; // 15 dk
const RATE_MAX = 100;

app.use((req, res, next) => {
  const key = req.ip || req.get('X-Device-Id') || 'unknown';
  const now = Date.now();
  
  if (!requestCounts.has(key)) {
    requestCounts.set(key, { count: 1, resetTime: now + RATE_WINDOW });
    return next();
  }
  
  const data = requestCounts.get(key);
  if (now > data.resetTime) {
    data.count = 1;
    data.resetTime = now + RATE_WINDOW;
    return next();
  }
  
  if (data.count >= RATE_MAX) {
    return res.status(429).json({ message: 'Cok fazla istek. Lutfen bekleyin.' });
  }
  
  data.count++;
  next();
});

// ============================================
// Error Handler
// ============================================
app.use((err, req, res, next) => {
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({ message: 'Gecersiz JSON body.' });
  }
  if (err.message === 'Not allowed by CORS') {
    return res.status(403).json({ message: 'CORS policy violation.' });
  }
  return next(err);
});

// ============================================
// Database Setup
// ============================================
const dockerDataDir = '/app/data';
const localDataDir = path.join(__dirname, 'data');
const resolvedDataDir = fs.existsSync(dockerDataDir) ? dockerDataDir : localDataDir;
fs.mkdirSync(resolvedDataDir, { recursive: true });

const dbPath = process.env.DB_PATH || path.join(resolvedDataDir, 'tasarimpass.db');
const db = new DatabaseSync(dbPath);

// Passwords tablosu - recovery_phrase_hash ile kullanici izolasyonu
db.exec(`
  CREATE TABLE IF NOT EXISTS passwords (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    recovery_phrase_hash TEXT NOT NULL,
    title TEXT NOT NULL,
    username TEXT,
    password TEXT NOT NULL,
    url TEXT,
    category TEXT DEFAULT 'Kisisel',
    notes TEXT,
    is_deleted INTEGER DEFAULT 0,
    deleted_at DATETIME,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )
`);

// Eski verileri korumak için migration (eger recovery_phrase_hash kolonu yoksa)
try {
  db.exec(`ALTER TABLE passwords ADD COLUMN recovery_phrase_hash TEXT DEFAULT 'legacy'`);
  console.log('[DB] Migration: recovery_phrase_hash kolonu eklendi');
} catch(e) {
  // Kolon zaten var, hata verme
}

// Request log tablosu
db.exec(`
  CREATE TABLE IF NOT EXISTS request_log (
    request_id TEXT PRIMARY KEY,
    password_id INTEGER NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )
`);

// Cihazlar tablosu (YENI)
db.exec(`
  CREATE TABLE IF NOT EXISTS devices (
    device_id TEXT PRIMARY KEY,
    recovery_phrase_hash TEXT NOT NULL,
    device_name TEXT,
    device_info TEXT,
    is_active INTEGER DEFAULT 1,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    last_used_at DATETIME DEFAULT CURRENT_TIMESTAMP
  )
`);

// Schema migration
function ensureColumn(table, col, def) {
  try {
    const cols = db.prepare(`PRAGMA table_info(${table})`).all();
    if (!cols.some(c => c.name === col)) {
      db.exec(`ALTER TABLE ${table} ADD COLUMN ${col} ${def}`);
    }
  } catch (e) {}
}

ensureColumn('passwords', 'url', 'TEXT');
ensureColumn('passwords', 'category', "TEXT DEFAULT 'Kisisel'");
ensureColumn('passwords', 'notes', 'TEXT');
ensureColumn('passwords', 'is_deleted', 'INTEGER DEFAULT 0');
ensureColumn('passwords', 'deleted_at', 'DATETIME');

// Cleanup
setInterval(() => {
  try {
    db.prepare("DELETE FROM passwords WHERE is_deleted = 1 AND deleted_at < datetime('now', '-7 days')").run();
    // Eski rate limit kayıtlarını temizle
    const now = Date.now();
    for (const [key, data] of requestCounts.entries()) {
      if (now > data.resetTime) requestCounts.delete(key);
    }
  } catch (err) {
    console.error('[Cleanup]', err.message);
  }
}, 1000 * 60 * 60);

// ============================================
// Yardımcı Fonksiyonlar
// ============================================
function normalizeCategory(value) {
  if (typeof value !== 'string' || value.trim() === '') return 'Kisisel';
  return value.trim();
}

function trimOrEmpty(value) {
  if (typeof value !== 'string') return '';
  return value.trim();
}

function normalizeRequestId(value) {
  if (typeof value !== 'string') return '';
  return value.trim().slice(0, 200);
}

// ============================================
// CİHAZ MİDDLEWARE
// ============================================
function checkDeviceAuth(req, res, next) {
  const deviceId = req.get('X-Device-Id');
  
  if (!deviceId) {
    return res.status(403).json({ message: 'Cihaz ID gerekli.' });
  }

  const device = db.prepare('SELECT * FROM devices WHERE device_id = ? AND is_active = 1').get(deviceId);
  
  if (!device) {
    return res.status(403).json({ message: 'Cihaz taninmamis veya devre disi.' });
  }

  db.prepare('UPDATE devices SET last_used_at = CURRENT_TIMESTAMP WHERE device_id = ?').run(deviceId);
  req.deviceId = deviceId;
  req.recoveryPhraseHash = device.recovery_phrase_hash; // Kullanici izolasyonu icin
  next();
}

// ============================================
// AUTH ROUTES (YENI)
// ============================================

// Cihaz kaydet
app.post('/auth/register-device', (req, res) => {
  try {
    const { deviceId, recoveryPhraseHash, deviceName, deviceInfo } = req.body || {};
    
    console.log(`[REGISTER] deviceId=${deviceId}, hash=${recoveryPhraseHash?.substring(0,20)}...`);
    
    if (!deviceId || !recoveryPhraseHash) {
      console.log('[REGISTER] Hata: Eksik parametre');
      return res.status(400).json({ message: 'Cihaz ID ve recovery phrase hash gerekli.' });
    }

    const existing = db.prepare('SELECT device_id FROM devices WHERE device_id = ?').get(deviceId);
    
    if (existing) {
      console.log(`[REGISTER] Cihaz zaten kayitli: ${deviceId}`);
      db.prepare('UPDATE devices SET last_used_at = CURRENT_TIMESTAMP WHERE device_id = ?').run(deviceId);
      return res.json({ message: 'Cihaz zaten kayitli.', deviceId });
    }

    db.prepare(`
      INSERT INTO devices (device_id, recovery_phrase_hash, device_name, device_info) 
      VALUES (?, ?, ?, ?)
    `).run(deviceId, recoveryPhraseHash, deviceName || 'Bilinmeyen', JSON.stringify(deviceInfo || {}));

    console.log(`[REGISTER] Yeni cihaz kaydedildi: ${deviceId}`);
    res.status(201).json({ message: 'Cihaz kaydedildi.', deviceId });
  } catch (err) {
    console.error(`[REGISTER] Hata: ${err.message}`);
    res.status(500).json({ message: err.message });
  }
});

// Cihaz doğrula
app.post('/auth/verify-device', (req, res) => {
  try {
    const { deviceId, recoveryPhrase } = req.body || {};
    
    if (!deviceId || !recoveryPhrase) {
      return res.status(400).json({ message: 'Cihaz ID ve recovery phrase gerekli.' });
    }

    const phraseHash = crypto.createHash('sha256').update(recoveryPhrase).digest('hex');
    const devices = db.prepare('SELECT * FROM devices WHERE recovery_phrase_hash = ?').all(phraseHash);
    
    // Bu anahtara ait şifreleri getir
    const passwords = db.prepare(`
      SELECT p.* FROM passwords p
      INNER JOIN devices d ON d.recovery_phrase_hash = ?
      WHERE p.is_deleted = 0
      GROUP BY p.id
      ORDER BY p.created_at DESC
    `).all(phraseHash);
    
    if (devices.length === 0) {
      // İlk cihaz
      db.prepare(`
        INSERT INTO devices (device_id, recovery_phrase_hash, device_name) 
        VALUES (?, ?, ?)
      `).run(deviceId, phraseHash, 'Yeni Cihaz');
      
      return res.json({ 
        message: 'Ilk cihaz olarak kaydedildi.', 
        verified: true, 
        isFirstDevice: true,
        passwords: passwords || []
      });
    }

    const existing = db.prepare('SELECT * FROM devices WHERE device_id = ?').get(deviceId);
    
    if (!existing) {
      db.prepare(`
        INSERT INTO devices (device_id, recovery_phrase_hash, device_name) 
        VALUES (?, ?, ?)
      `).run(deviceId, phraseHash, 'Ek Cihaz');
    } else {
      db.prepare('UPDATE devices SET last_used_at = CURRENT_TIMESTAMP WHERE device_id = ?').run(deviceId);
    }

    res.json({ 
      message: 'Cihaz dogrulandi.', 
      verified: true, 
      isFirstDevice: false, 
      otherDevices: devices.length,
      passwords: passwords || []
    });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

// ============================================
// PASSWORD ROUTES
// ============================================

app.get('/health', (_req, res) => {
  res.json({ ok: true, dbPath, now: new Date().toISOString() });
});

app.get('/stats', checkDeviceAuth, (req, res) => {
  try {
    const hash = req.recoveryPhraseHash;
    const total = db.prepare('SELECT COUNT(*) as count FROM passwords WHERE is_deleted = 0 AND recovery_phrase_hash = ?').get(hash);
    const deleted = db.prepare('SELECT COUNT(*) as count FROM passwords WHERE is_deleted = 1 AND recovery_phrase_hash = ?').get(hash);
    const byCategory = db.prepare('SELECT category, COUNT(*) as count FROM passwords WHERE is_deleted = 0 AND recovery_phrase_hash = ? GROUP BY category').all(hash);
    
    res.json({
      total: total.count,
      deleted: deleted.count,
      byCategory: byCategory.reduce((acc, row) => { acc[row.category] = row.count; return acc; }, {}),
    });
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

app.get('/passwords', checkDeviceAuth, (req, res) => {
  try {
    const { category } = req.query;
    const hash = req.recoveryPhraseHash;
    const allAliases = new Set(['Tumu', 'Tum', 'Tümü', 'Tumü', 'tumu', 'tum', 'tümü', 'tüm']);
    const useCategoryFilter = typeof category === 'string' && !allAliases.has(category.trim());

    const query = useCategoryFilter
      ? 'SELECT * FROM passwords WHERE is_deleted = 0 AND recovery_phrase_hash = ? AND category = ? ORDER BY created_at DESC'
      : 'SELECT * FROM passwords WHERE is_deleted = 0 AND recovery_phrase_hash = ? ORDER BY created_at DESC';

    const stmt = db.prepare(query);
    const rows = useCategoryFilter ? stmt.all(hash, category.trim()) : stmt.all(hash);
    res.json(rows);
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

app.post('/passwords', checkDeviceAuth, (req, res) => {
  try {
    const { title, username, password, url, category, notes } = req.body || {};
    const hash = req.recoveryPhraseHash;
    const cleanTitle = trimOrEmpty(title);
    const cleanPassword = typeof password === 'string' ? password : '';
    const requestId = normalizeRequestId(req.get('X-Request-Id'));

    if (!cleanTitle || !cleanPassword) {
      return res.status(400).json({ message: 'Baslik ve sifre zorunludur.' });
    }

    if (requestId) {
      const existing = db.prepare('SELECT password_id FROM request_log WHERE request_id = ?').get(requestId);
      if (existing && Number(existing.password_id) > 0) {
        return res.status(201).json({ message: 'Sifre zaten eklendi', id: Number(existing.password_id), deduplicated: true });
      }
    }

    const createPassword = db.prepare('INSERT INTO passwords (recovery_phrase_hash, title, username, password, url, category, notes) VALUES (?, ?, ?, ?, ?, ?, ?)');
    const logRequest = db.prepare('INSERT INTO request_log (request_id, password_id) VALUES (?, ?)');

    let createdId = 0;
    db.exec('BEGIN IMMEDIATE');
    try {
      const result = createPassword.run(hash, cleanTitle, trimOrEmpty(username), cleanPassword, trimOrEmpty(url), normalizeCategory(category), trimOrEmpty(notes));
      createdId = Number(result.lastInsertRowid);
      if (requestId) logRequest.run(requestId, createdId);
      db.exec('COMMIT');
    } catch (txErr) {
      db.exec('ROLLBACK');
      throw txErr;
    }

    return res.status(201).json({ message: 'Sifre eklendi', id: createdId });
  } catch (err) {
    if (typeof err?.message === 'string' && err.message.includes('UNIQUE constraint failed')) {
      const requestId = normalizeRequestId(req.get('X-Request-Id'));
      if (requestId) {
        const existing = db.prepare('SELECT password_id FROM request_log WHERE request_id = ?').get(requestId);
        if (existing && Number(existing.password_id) > 0) {
          return res.status(201).json({ message: 'Sifre zaten eklendi', id: Number(existing.password_id), deduplicated: true });
        }
      }
    }
    return res.status(500).json({ message: err.message });
  })
});

app.put('/passwords/:id', checkDeviceAuth, (req, res) => {
  try {
    const id = Number(req.params.id);
    const hash = req.recoveryPhraseHash;
    if (!Number.isFinite(id) || id <= 0) return res.status(400).json({ message: 'Gecersiz id.' });

    const { title, username, password, url, category, notes } = req.body || {};
    const cleanTitle = trimOrEmpty(title);
    const cleanPassword = typeof password === 'string' ? password : '';
    if (!cleanTitle || !cleanPassword) return res.status(400).json({ message: 'Baslik ve sifre zorunludur.' });

    const result = db.prepare('UPDATE passwords SET title=?, username=?, password=?, url=?, category=?, notes=?, updated_at=CURRENT_TIMESTAMP WHERE id=? AND recovery_phrase_hash=?')
      .run(cleanTitle, trimOrEmpty(username), cleanPassword, trimOrEmpty(url), normalizeCategory(category), trimOrEmpty(notes), id, hash);

    if (result.changes === 0) return res.status(404).json({ message: 'Kayit bulunamadi veya yetkisiz erisim.' });
    return res.json({ message: 'Sifre guncellendi' });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

app.delete('/passwords/:id', checkDeviceAuth, (req, res) => {
  try {
    const id = Number(req.params.id);
    const hash = req.recoveryPhraseHash;
    if (!Number.isFinite(id) || id <= 0) return res.status(400).json({ message: 'Gecersiz id.' });

    const result = db.prepare('UPDATE passwords SET is_deleted=1, deleted_at=CURRENT_TIMESTAMP WHERE id=? AND recovery_phrase_hash=?').run(id, hash);
    if (result.changes === 0) return res.status(404).json({ message: 'Kayit bulunamadi veya yetkisiz erisim.' });
    return res.json({ message: 'Cop kutusuna tasindi' });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

app.get('/trash', checkDeviceAuth, (req, res) => {
  try {
    const hash = req.recoveryPhraseHash;
    const rows = db.prepare('SELECT * FROM passwords WHERE is_deleted = 1 AND recovery_phrase_hash = ? ORDER BY deleted_at DESC').all(hash);
    res.json(rows);
  } catch (err) {
    res.status(500).json({ message: err.message });
  }
});

app.post('/trash/:id/restore', checkDeviceAuth, (req, res) => {
  try {
    const id = Number(req.params.id);
    const hash = req.recoveryPhraseHash;
    if (!Number.isFinite(id) || id <= 0) return res.status(400).json({ message: 'Gecersiz id.' });

    const result = db.prepare('UPDATE passwords SET is_deleted=0, deleted_at=NULL WHERE id=? AND recovery_phrase_hash=?').run(id, hash);
    if (result.changes === 0) return res.status(404).json({ message: 'Kayit bulunamadi veya yetkisiz erisim.' });
    return res.json({ message: 'Geri yuklendi' });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

app.delete('/trash/:id/permanent', checkDeviceAuth, (req, res) => {
  try {
    const id = Number(req.params.id);
    const hash = req.recoveryPhraseHash;
    if (!Number.isFinite(id) || id <= 0) return res.status(400).json({ message: 'Gecersiz id.' });

    const result = db.prepare('DELETE FROM passwords WHERE id=? AND is_deleted=1 AND recovery_phrase_hash=?').run(id, hash);
    if (result.changes === 0) return res.status(404).json({ message: 'Kayit bulunamadi veya yetkisiz erisim.' });
    return res.json({ message: 'Kalici silindi' });
  } catch (err) {
    return res.status(500).json({ message: err.message });
  }
});

// ============================================
// Server Start - PORT 3000
// ============================================
const port = 3000;
const host = '0.0.0.0';

app.listen(port, host, () => {
  console.log(`[Kasa API] Running on http://${host}:${port}`);
  console.log(`[Kasa API] Database: ${dbPath}`);
  console.log(`[Kasa API] Device Auth: Aktif`);
  console.log(`[Kasa API] Time: ${new Date().toISOString()}`);
});

app.use((err, _req, res, _next) => {
  console.error('[Error]', err);
  if (res.headersSent) return;
  res.status(500).json({ message: err?.message || 'Sunucu hatasi.' });
});
