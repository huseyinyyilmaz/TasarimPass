import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/server_config_service.dart';

class SetupWizardScreen extends StatefulWidget {
  const SetupWizardScreen({
    super.key,
    this.forceCompletion = false,
  });

  final bool forceCompletion;

  @override
  State<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends State<SetupWizardScreen> {
  static const int _quickScanBatchSize = 32;
  static const int _quickScanMaxCandidates = 520;
  static const Duration _quickScanTimeout = Duration(milliseconds: 700);

  final PageController _pageController = PageController();
  final TextEditingController _hostController = TextEditingController();
  final TextEditingController _portController = TextEditingController(text: '3000');

  int _step = 0;
  bool _testing = false;
  bool _saving = false;
  bool _useHttps = false;
  bool _isQuickScanRunning = false;
  bool _connectionValidated = false;
  bool _suppressDirtyFlag = false;
  String _lastTestedBaseUrl = '';
  String _statusMessage = '';
  Color _statusColor = Colors.white70;
  InstallationPlatform _platform = InstallationPlatform.linux;
  final List<String> _foundServers = <String>[];

  @override
  void initState() {
    super.initState();
    _hostController.addListener(_onConnectionInputChanged);
    _portController.addListener(_onConnectionInputChanged);
    unawaited(_loadSavedSetup());
  }

  @override
  void dispose() {
    _hostController.removeListener(_onConnectionInputChanged);
    _portController.removeListener(_onConnectionInputChanged);
    _pageController.dispose();
    _hostController.dispose();
    _portController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedSetup() async {
    final snapshot = await ServerConfigService.loadSnapshot();
    final parts = ServerConfigService.parseBaseUrl(snapshot.baseUrl);
    if (!mounted) return;

    _suppressDirtyFlag = true;
    _hostController.text = parts.host;
    _portController.text = parts.port.toString();
    setState(() {
      _platform = snapshot.platform;
      _useHttps = parts.useHttps;
      _connectionValidated = false;
      _lastTestedBaseUrl = '';
      if (snapshot.wizardCompleted) {
        _statusMessage =
            'Kayitli ayarlar yuklendi. Kaydetmeden once baglantiyi tekrar test edin.';
        _statusColor = Colors.white70;
      }
    });
    _suppressDirtyFlag = false;
  }

  void _onConnectionInputChanged() {
    if (_suppressDirtyFlag) return;
    _markConnectionDirty();
  }

  void _markConnectionDirty() {
    if (!_connectionValidated && _statusColor != Colors.greenAccent) return;
    setState(() {
      _connectionValidated = false;
      _lastTestedBaseUrl = '';
      if (_statusColor == Colors.greenAccent) {
        _statusMessage =
            'Adres degisti. Kaydetmeden once tekrar baglanti testi yapin.';
        _statusColor = Colors.orangeAccent;
      }
    });
  }

  void _nextStep() {
    if (_step >= 4) return;
    setState(() => _step += 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  void _prevStep() {
    if (_step <= 0) return;
    setState(() => _step -= 1);
    _pageController.animateToPage(
      _step,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
  }

  String _unwrapIpv6Brackets(String input) {
    var value = input.trim();
    if (value.startsWith('[') && value.endsWith(']') && value.length > 2) {
      value = value.substring(1, value.length - 1).trim();
    }
    return value;
  }

  bool _isIpv4Address(String input) {
    final match = RegExp(r'^(\d{1,3}\.){3}\d{1,3}$').firstMatch(input);
    if (match == null) return false;

    final parts = input.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
    }
    return true;
  }

  bool _isIpv6Address(String input) {
    final candidate = _unwrapIpv6Brackets(input);
    return candidate.contains(':') &&
        RegExp(r'^[0-9a-fA-F:]+$').hasMatch(candidate);
  }

  String? _validateInputs() {
    final host = _hostController.text.trim();
    final unwrappedHost = _unwrapIpv6Brackets(host);
    final isIpv6 = _isIpv6Address(unwrappedHost);

    if (host.isEmpty) return 'Sunucu adresi bos olamaz.';
    if (host.contains(RegExp(r'\s'))) return 'Sunucu adresinde bosluk olamaz.';
    if (host.startsWith('http://') || host.startsWith('https://')) {
      return 'Sadece host/IP girin. http:// yazmayin.';
    }
    if (host.contains('/') || host.contains('?') || host.contains('#')) {
      return 'Sunucu alanina sadece host/IP yazin.';
    }
    if (host.contains(':') && !isIpv6) {
      return 'Portu ayri alana yazin.';
    }
    if (host.startsWith('.') || host.endsWith('.') || host.contains('..')) {
      return 'Host/IP formati gecersiz.';
    }
    if (!isIpv6 && !RegExp(r'^[a-zA-Z0-9.-]+$').hasMatch(host)) {
      return 'Host/IP formati gecersiz.';
    }

    final port = int.tryParse(_portController.text.trim());
    if (port == null || port < 1 || port > 65535) {
      return 'Port 1-65535 arasinda olmalidir.';
    }

    return null;
  }

  String _buildBaseUrlFromInputs() {
    final port = int.parse(_portController.text.trim());
    return ServerConfigService.buildBaseUrl(
      host: _hostController.text,
      port: port,
      useHttps: _useHttps,
    );
  }

  int _quickScanPort() {
    final parsed = int.tryParse(_portController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 65535) {
      return 3000;
    }
    return parsed;
  }

  void _addCandidate(List<String> target, String host) {
    final value = host.trim();
    if (value.isEmpty) return;
    if (target.contains(value)) return;
    target.add(value);
  }

  List<int> _prioritizedHostSuffixes(int currentSuffix) {
    final out = <int>[
      currentSuffix,
      1,
      2,
      5,
      10,
      20,
      30,
      40,
      50,
      60,
      70,
      80,
      90,
      100,
      110,
      120,
      130,
      131,
      140,
      150,
      160,
      170,
      180,
      190,
      200,
      210,
      220,
      230,
      240,
      250,
      254,
    ];

    for (var delta = 1; delta <= 12; delta++) {
      out.add(currentSuffix - delta);
      out.add(currentSuffix + delta);
    }

    return out.where((v) => v >= 1 && v <= 254).toSet().toList(growable: false);
  }

  void _addSubnetCandidates(
    List<String> candidates,
    String subnet, {
    int? currentSuffix,
    bool includeFullRange = false,
  }) {
    if (currentSuffix != null) {
      for (final suffix in _prioritizedHostSuffixes(currentSuffix)) {
        _addCandidate(candidates, '$subnet.$suffix');
      }
    } else {
      for (final suffix in const <int>[
        1, 2, 5, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130,
        131, 140, 150, 160, 170, 180, 190, 200, 210, 220, 230, 240, 250, 254,
      ]) {
        _addCandidate(candidates, '$subnet.$suffix');
      }
    }

    if (!includeFullRange) return;
    for (var suffix = 1; suffix <= 254; suffix++) {
      _addCandidate(candidates, '$subnet.$suffix');
    }
  }

  List<String> _buildQuickScanCandidates() {
    final candidates = <String>[];
    final currentHost = _hostController.text.trim();

    if (currentHost.isNotEmpty) {
      _addCandidate(candidates, currentHost);
    }

    final commonSubnets = <String>[
      '192.168.1', '192.168.0', '192.168.2', '192.168.3',
      '192.168.4', '192.168.5', '192.168.10', '192.168.31',
      '192.168.50', '192.168.88', '192.168.100',
      '10.0.0', '10.0.1', '10.0.2', '10.0.3',
      '10.1.1', '10.1.10', '10.10.10',
      '172.16.0', '172.17.0', '172.20.0', '172.21.0',
      '172.25.0', '172.30.0',
    ];

    String? currentSubnet;
    int? currentSuffix;
    if (_isIpv4Address(currentHost)) {
      final octets = currentHost.split('.');
      if (octets.length == 4) {
        currentSubnet = '${octets[0]}.${octets[1]}.${octets[2]}';
        currentSuffix = int.tryParse(octets[3]);
      }
    }

    if (currentSubnet != null) {
      commonSubnets.remove(currentSubnet);
      _addSubnetCandidates(
        candidates,
        currentSubnet,
        currentSuffix: currentSuffix,
        includeFullRange: true,
      );
    } else {
      final primarySubnet = commonSubnets.removeAt(0);
      _addSubnetCandidates(candidates, primarySubnet, includeFullRange: true);
      final secondarySubnet = commonSubnets.removeAt(0);
      _addSubnetCandidates(candidates, secondarySubnet, includeFullRange: true);
    }

    for (final subnet in commonSubnets) {
      _addSubnetCandidates(candidates, subnet);
      if (candidates.length >= _quickScanMaxCandidates) {
        break;
      }
    }

    _addCandidate(candidates, 'localhost');
    _addCandidate(candidates, '127.0.0.1');

    return candidates.take(_quickScanMaxCandidates).toList(growable: false);
  }

  Future<void> _quickScan() async {
    final scheme = _useHttps ? 'https' : 'http';
    final port = _quickScanPort();
    
    // Önce mevcut IP'den subnet tespiti
    final currentHost = _hostController.text.trim();
    String? detectedSubnet;
    if (_isIpv4Address(currentHost)) {
      final octets = currentHost.split('.');
      detectedSubnet = '${octets[0]}.${octets[1]}.${octets[2]}';
    }
    
    final candidates = _buildQuickScanCandidates();

    setState(() {
      _isQuickScanRunning = true;
      _foundServers.clear();
      if (detectedSubnet != null) {
        _statusMessage = 'Taranıyor: $detectedSubnet.x ağı (port: $port)...';
      } else {
        _statusMessage = 'Taranıyor: $scheme://<host>:$port (${candidates.length} aday)...';
      }
      _statusColor = Colors.white70;
    });

    final found = <String>[];
    int progress = 0;
    
    for (var i = 0; i < candidates.length; i += _quickScanBatchSize) {
      final batch = candidates.skip(i).take(_quickScanBatchSize).toList(growable: false);
      
      // Progress güncelle
      if (mounted && i % 64 == 0) {
        setState(() {
          progress = ((i / candidates.length) * 100).round();
          _statusMessage = 'Taranıyor... %$progress (${found.length} bulundu)';
        });
      }
      
      final results = await Future.wait(
        batch.map((host) async {
          try {
            final baseUrl = ServerConfigService.buildBaseUrl(
              host: host,
              port: port,
              useHttps: _useHttps,
            );
            return await ApiService.isServerAvailable(baseUrlOverride: baseUrl)
                .timeout(_quickScanTimeout);
          } catch (_) {
            return false;
          }
        }),
      );

      for (var index = 0; index < batch.length; index++) {
        if (results[index]) {
          _addCandidate(found, batch[index]);
          debugPrint('Sunucu bulundu: ${batch[index]}:$port');
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _isQuickScanRunning = false;
      _foundServers
        ..clear()
        ..addAll(found);
      if (_foundServers.isEmpty) {
        String ipMessage = '';
        if (detectedSubnet != null) {
          ipMessage = '\n\nBilgisayarınızın IP: $detectedSubnet.XXX\n'
              'Telefon ve bilgisayar aynı WiFi\'de mi kontrol edin.';
        }
        _statusMessage =
            'Sunucu bulunamadı.$ipMessage\n\n'
            'Manuel olarak IP adresini girin veya:\n'
            '1. Bilgisayarda sunucunun çalıştığından emin olun\n'
            '2. Güvenlik duvarını kontrol edin\n'
            '3. Aynı WiFi ağında olduğunuzu doğrulayın';
        _statusColor = Colors.orangeAccent;
      } else {
        _statusMessage =
            '✅ ${_foundServers.length} sunucu bulundu!\n'
            'IP adresine tıklayarak seçin.';
        _statusColor = Colors.greenAccent;
      }
    });
  }

  Future<void> _testConnection() async {
    if (kReleaseMode && !_useHttps) {
      setState(() {
        _connectionValidated = false;
        _lastTestedBaseUrl = '';
        _statusMessage =
            'Release modunda baglanti testi icin HTTPS secilmelidir.';
        _statusColor = Colors.orangeAccent;
      });
      return;
    }

    final validationError = _validateInputs();
    if (validationError != null) {
      setState(() {
        _statusMessage = validationError;
        _statusColor = Colors.orangeAccent;
      });
      return;
    }

    final testBaseUrl = _buildBaseUrlFromInputs();
    setState(() {
      _testing = true;
      _connectionValidated = false;
      _lastTestedBaseUrl = '';
      _statusMessage = 'Baglanti test ediliyor...';
      _statusColor = Colors.white70;
    });

    final ok = await ApiService.isServerAvailable(baseUrlOverride: testBaseUrl);
    if (!mounted) return;

    setState(() {
      _testing = false;
      if (ok) {
        _connectionValidated = true;
        _lastTestedBaseUrl = testBaseUrl;
        _statusMessage = 'Baglanti basarili. Kaydetmeye hazirsiniz.';
        _statusColor = Colors.greenAccent;
      } else {
        _connectionValidated = false;
        _lastTestedBaseUrl = '';
        _statusMessage =
            'Baglanti kurulamadi. Bilgisayarin acik ve ayni agda oldugundan emin olun.';
        _statusColor = Colors.orangeAccent;
      }
    });
  }

  Future<void> _saveSetup() async {
    if (kReleaseMode && !_useHttps) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Release modunda HTTPS secmeden kurulum kaydedilemez.'),
        ),
      );
      return;
    }

    final validationError = _validateInputs();
    if (validationError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validationError)),
      );
      return;
    }

    final baseUrl = _buildBaseUrlFromInputs();
    if (!_connectionValidated || _lastTestedBaseUrl != baseUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kaydetmeden once mevcut adres ile baglanti testi yapin.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ServerConfigService.setPlatform(_platform);
      await ServerConfigService.setBaseUrl(baseUrl);
      await ServerConfigService.setWizardCompleted(true);
      await AuthService.completeSetup(serverBaseUrl: baseUrl); // Önemli! Kurulum tamamlandı işaretle
      if (!mounted) return;
      _nextStep();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Ayarlar kaydedilemedi. Tekrar deneyin.';
        _statusColor = Colors.orangeAccent;
      });
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Panoya kopyalandi.')),
    );
  }

  // Windows kurulum adımları
  String _windowsStep1NodeJs() {
    return '''⚠️ ÖNEMLİ: Node.js Sürüm Seçimi

Native modüller (better-sqlite3) için LTS sürümü kullanın:

1) İNDİRME:
   https://nodejs.org/dist/v20.11.0/node-v20.11.0-x64.msi
   
   💡 Node 21+ sürümleri native modül hatası verebilir!
   💡 20.x LTS sürümünü kullanın

2) KURULUM:
   - .msi dosyasını çalıştırın
   - "Next" ile ilerleyin
   - 📁 KURULUM YERİ:
     Varsayılanı kullanın (C:\\Program Files\\nodejs)
     Türkçe karakter içeren klasörlere kurmayın!
   - "Add to PATH" seçili olduğundan emin olun

3) KONTROL:
   CMD/PowerShell açın:
   node --version
   # v20.11.0 görmelisiniz''';
  }

  String _windowsStep2Project() {
    return '''Proje Klasörünü Oluşturun:

1) Bilgisayarınızda bir klasör oluşturun:
   C:\\kasa-api

2) Klasörün içine girin

3) server.js dosyasını bu klasöre kopyalayın
   (Yandaki kodu kopyalayıp server.js olarak kaydedin)''';
  }

  String _windowsStep3ServerCode() {
    return '''const fs = require('fs');
const path = require('path');
const http = require('http');
const URL = require('url').URL;
const crypto = require('crypto');

// SQLite için better-sqlite3 kullan
let Database;
try {
  Database = require('better-sqlite3');
} catch (e) {
  console.error('better-sqlite3 modulu bulunamadi. Yukleyin: npm install better-sqlite3');
  process.exit(1);
}

const host = process.env.HOST || '0.0.0.0';
const port = Number(process.env.PORT || 3000);
const dataDir = path.join(__dirname, 'data');
fs.mkdirSync(dataDir, { recursive: true });
const dbPath = path.join(dataDir, 'tasarimpass.db');
const db = new Database(dbPath);

db.exec(`
  CREATE TABLE IF NOT EXISTS passwords (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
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

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type,X-Request-Id,X-Device-Id',
  });
  res.end(JSON.stringify(payload));
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', chunk => {
      raw += chunk;
      if (raw.length > 1024 * 1024) {
        req.destroy();
        reject(new Error('Too large'));
      }
    });
    req.on('end', () => {
      try { resolve(JSON.parse(raw)); } catch (e) { resolve({}); }
    });
  });
}

const server = http.createServer(async (req, res) => {
  try {
    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type,X-Request-Id,X-Device-Id',
      });
      return res.end();
    }

    const url = new URL(req.url, `http://\${host}:\${port}`);
    const pathname = url.pathname;

    if (req.method === 'GET' && pathname === '/health') {
      return sendJson(res, 200, { ok: true, dbPath, now: new Date().toISOString() });
    }

    if (req.method === 'GET' && pathname === '/passwords') {
      const rows = db.prepare('SELECT * FROM passwords WHERE is_deleted = 0 ORDER BY created_at DESC').all();
      return sendJson(res, 200, rows);
    }

    if (req.method === 'POST' && pathname === '/passwords') {
      const body = await readBody(req);
      const result = db.prepare(
        'INSERT INTO passwords (title, username, password, url, category, notes) VALUES (?, ?, ?, ?, ?, ?)'
      ).run(body.title || '', body.username || '', body.password || '', body.url || '', body.category || 'Kisisel', body.notes || '');
      return sendJson(res, 201, { id: result.lastInsertRowid, message: 'Kaydedildi' });
    }

    if (req.method === 'PUT' && pathname.startsWith('/passwords/')) {
      const id = Number(pathname.split('/')[2]);
      const body = await readBody(req);
      db.prepare('UPDATE passwords SET title=?, username=?, password=?, url=?, category=?, notes=?, updated_at=CURRENT_TIMESTAMP WHERE id=?')
        .run(body.title || '', body.username || '', body.password || '', body.url || '', body.category || 'Kisisel', body.notes || '', id);
      return sendJson(res, 200, { message: 'Guncellendi' });
    }

    if (req.method === 'DELETE' && pathname.startsWith('/passwords/')) {
      const id = Number(pathname.split('/')[2]);
      db.prepare('UPDATE passwords SET is_deleted=1, deleted_at=CURRENT_TIMESTAMP WHERE id=?').run(id);
      return sendJson(res, 200, { message: 'Silindi' });
    }

    sendJson(res, 404, { message: 'Not found' });
  } catch (e) {
    console.error(e);
    sendJson(res, 500, { message: 'Sunucu hatasi' });
  }
});

server.listen(port, host, () => {
  console.log('Kasa API running on http://' + host + ':' + port);
});''';
  }

  String _windowsStep4Dependencies() {
    return '''⚠️ KRİTİK: Python & C++ Derleme Araçları

Native modüller için gerekli araçları kurun:

1) PYTHON KURULUMU:
   https://www.python.org/downloads/
   
   ⚠️ ÖNEMLİ: Kurulumda şunları işaretleyin:
   ✅ "Add Python to PATH"
   ✅ "Disable path length limit"
   
   📁 Kurulum yeri: C:\\Python311 (Türkçe klasör yok!)

2) VISUAL STUDIO BUILD TOOLS:
   https://visualstudio.microsoft.com/visual-cpp-build-tools/
   
   İndir ve şu workload'u seç:
   ✅ "Desktop development with C++"
   
   VEYA sadece gerekli bileşenler:
   - MSVC v143 - VS 2022 C++ x64/x86 build tools
   - Windows 10/11 SDK

3) ALTERNATİF (Daha kolay):
   npm install --global windows-build-tools
   
   ⚠️ Bu komut otomatik Python ve C++ araçları kurar

4) KONTROL:
   python --version
   # Python 3.x görmelisiniz''';
  }

  String _windowsStep5Start() {
    return '''Paketleri Yükleyin ve Başlatın:

1) PROJE BAŞLATMA:
   cd C:\\kasa-api
   npm init -y

2) BETTER-SQLITE3 KURULUMU (Önemli!):
   
   📌 Genel kurulum:
   npm install better-sqlite3
   
   📌 EĞER HATA ALIRSANIZ (Türkçe Windows):
   
   Çözüm 1 - PowerShell yönetici olarak:
   npm install better-sqlite3 --build-from-source
   
   Çözüm 2 - node-gyp yenile:
   npm rebuild better-sqlite3
   
   Çözüm 3 - Python path belirt:
   npm config set python "C:\\Python311\\python.exe"
   npm install better-sqlite3

3) HATA: "Cannot find module better-sqlite3":
   - node_modules klasörünü sil
   - npm cache clean --force
   - npm install

4) SUNUCUYU BAŞLAT:
   node server.js
   
   Başarılı mesaj:
   "Kasa API running on http://0.0.0.0:3000"

5) TEST:
   http://localhost:3000/health''';
  }

  String _windowsStep6IpAddress() {
    return '''IP Adresinizi Bulun:

1) CMD veya PowerShell açın

2) Şu komutu yazın:
   ipconfig

3) "IPv4 Address" veya "IPv4 Adresi" satırını bulun
   Örnek: 192.168.1.100

4) Bu IP'yi bir sonraki adımda kullanacaksınız

💡 Aynı WiFi ağında olduğunuzdan emin olun!''';
  }

  // Linux kurulum adımları - Tab yapısı için ayrı fonksiyonlar
  String _linuxStackYaml() {
    return '''version: '3.8'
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
        const fs = require('fs');
        const path = require('path');
        const http = require('http');
        const URL = require('url').URL;
        const crypto = require('crypto');
        const DatabaseSync = require('node:sqlite').DatabaseSync;

        const host = process.env.HOST || '0.0.0.0';
        const port = Number(process.env.PORT || 3000);

        const dataDir = '/app/data';
        fs.mkdirSync(dataDir, { recursive: true });
        const dbPath = path.join(dataDir, 'tasarimpass.db');
        const db = new DatabaseSync(dbPath);

        db.exec(
          "CREATE TABLE IF NOT EXISTS passwords (" +
          "id INTEGER PRIMARY KEY AUTOINCREMENT," +
          "title TEXT NOT NULL," +
          "username TEXT," +
          "password TEXT NOT NULL," +
          "url TEXT," +
          "category TEXT DEFAULT 'Kisisel'," +
          "notes TEXT," +
          "is_deleted INTEGER DEFAULT 0," +
          "deleted_at DATETIME," +
          "created_at DATETIME DEFAULT CURRENT_TIMESTAMP," +
          "updated_at DATETIME DEFAULT CURRENT_TIMESTAMP" +
          ")"
        );

        function sendJson(res, statusCode, payload) {
          res.writeHead(statusCode, {
            'Content-Type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
            'Access-Control-Allow-Headers': 'Content-Type,X-Request-Id,X-Device-Id',
          });
          res.end(JSON.stringify(payload));
        }

        function readBody(req) {
          return new Promise(function (resolve, reject) {
            let raw = '';
            req.on('data', function (chunk) {
              raw += chunk;
              if (raw.length > 1024 * 1024) {
                reject(new Error('Body too large'));
                req.destroy();
              }
            });
            req.on('end', function () {
              if (!raw) { resolve({}); return; }
              try { resolve(JSON.parse(raw)); } catch (_e) { reject(new Error('Invalid JSON')); }
            });
            req.on('error', reject);
          });
        }

        function trimOrEmpty(v) { return typeof v !== 'string' ? '' : v.trim(); }
        function normalizeCategory(v) { return trimOrEmpty(v) || 'Kisisel'; }

        const server = http.createServer(async function (req, res) {
          try {
            if (req.method === 'OPTIONS') {
              res.writeHead(204, {
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
                'Access-Control-Allow-Headers': 'Content-Type,X-Request-Id,X-Device-Id',
              });
              res.end(); return;
            }

            const url = new URL(req.url, 'http://localhost');
            const pathname = url.pathname;
            const parts = pathname.split('/').filter(Boolean);

            if (req.method === 'GET' && pathname === '/health') {
              sendJson(res, 200, { ok: true, dbPath: dbPath, now: new Date().toISOString() });
              return;
            }

            if (req.method === 'GET' && pathname === '/passwords') {
              const category = trimOrEmpty(url.searchParams.get('category'));
              const useCategory = category && category !== 'Tumu' && category !== 'Tum';
              const rows = useCategory
                ? db.prepare('SELECT * FROM passwords WHERE is_deleted = 0 AND category = ? ORDER BY created_at DESC').all(category)
                : db.prepare('SELECT * FROM passwords WHERE is_deleted = 0 ORDER BY created_at DESC').all();
              sendJson(res, 200, rows); return;
            }

            if (req.method === 'POST' && pathname === '/passwords') {
              const body = await readBody(req);
              const title = trimOrEmpty(body.title);
              const password = typeof body.password === 'string' ? body.password : '';
              if (!title || !password) {
                sendJson(res, 400, { message: 'title ve password gerekli' }); return;
              }
              const result = db.prepare(
                'INSERT INTO passwords (title, username, password, url, category, notes) VALUES (?, ?, ?, ?, ?, ?)'
              ).run(title, trimOrEmpty(body.username), password, trimOrEmpty(body.url), normalizeCategory(body.category), trimOrEmpty(body.notes));
              sendJson(res, 201, { id: Number(result.lastInsertRowid), message: 'Kaydedildi' }); return;
            }

            if (req.method === 'PUT' && parts.length === 2 && parts[0] === 'passwords') {
              const id = Number(parts[1]);
              if (!id) { sendJson(res, 400, { message: 'Gecersiz id' }); return; }
              const body = await readBody(req);
              const title = trimOrEmpty(body.title);
              const password = typeof body.password === 'string' ? body.password : '';
              if (!title || !password) { sendJson(res, 400, { message: 'title ve password gerekli' }); return; }
              const result = db.prepare('UPDATE passwords SET title = ?, username = ?, password = ?, url = ?, category = ?, notes = ?, updated_at = CURRENT_TIMESTAMP WHERE id = ? AND is_deleted = 0')
                .run(title, trimOrEmpty(body.username), password, trimOrEmpty(body.url), normalizeCategory(body.category), trimOrEmpty(body.notes), id);
              if (result.changes === 0) { sendJson(res, 404, { message: 'Kayit bulunamadi' }); return; }
              sendJson(res, 200, { message: 'Guncellendi' }); return;
            }

            if (req.method === 'DELETE' && parts.length === 2 && parts[0] === 'passwords') {
              const id = Number(parts[1]);
              if (!id) { sendJson(res, 400, { message: 'Gecersiz id' }); return; }
              const result = db.prepare('UPDATE passwords SET is_deleted = 1, deleted_at = CURRENT_TIMESTAMP, updated_at = CURRENT_TIMESTAMP WHERE id = ? AND is_deleted = 0').run(id);
              if (result.changes === 0) { sendJson(res, 404, { message: 'Kayit bulunamadi' }); return; }
              sendJson(res, 200, { message: 'Cop kutusuna tasindi' }); return;
            }

            if (req.method === 'GET' && pathname === '/trash') {
              const rows = db.prepare('SELECT * FROM passwords WHERE is_deleted = 1 ORDER BY deleted_at DESC').all();
              sendJson(res, 200, rows); return;
            }

            if (req.method === 'POST' && parts.length === 3 && parts[0] === 'trash' && parts[2] === 'restore') {
              const id = Number(parts[1]);
              if (!id) { sendJson(res, 400, { message: 'Gecersiz id' }); return; }
              const result = db.prepare('UPDATE passwords SET is_deleted = 0, deleted_at = NULL, updated_at = CURRENT_TIMESTAMP WHERE id = ? AND is_deleted = 1').run(id);
              if (result.changes === 0) { sendJson(res, 404, { message: 'Kayit bulunamadi' }); return; }
              sendJson(res, 200, { message: 'Geri yuklendi' }); return;
            }

            if (req.method === 'DELETE' && parts.length === 3 && parts[0] === 'trash' && parts[2] === 'permanent') {
              const id = Number(parts[1]);
              if (!id) { sendJson(res, 400, { message: 'Gecersiz id' }); return; }
              const result = db.prepare('DELETE FROM passwords WHERE id = ? AND is_deleted = 1').run(id);
              if (result.changes === 0) { sendJson(res, 404, { message: 'Kayit bulunamadi' }); return; }
              sendJson(res, 200, { message: 'Kalici silindi' }); return;
            }

            sendJson(res, 404, { message: 'Not found' });
          } catch (e) {
            console.error('[api-error]', e && e.message ? e.message : e);
            sendJson(res, 500, { message: 'Sunucu hatasi' });
          }
        });

        server.listen(port, host, function () {
          console.log('Kasa API running on http://0.0.0.0:' + String(port));
          console.log('Database: ' + dbPath);
        });
        EOF
        node /app/server.js

volumes:
  kasa_data:''';
  }

  String _linuxStep1Portainer() {
    return '''1) Portainer web arayüzüne gidin:
   http://SUNUCU_IP:9000
   
   💡 Not: 9000 Portainer'in arayüz portudur
      API'miz kurulumdan sonra 3000 portunda çalışacak

2) Sol menüden "Stacks" seçeneğine tıklayın

3) "Add stack" butonuna basın

4) Name alanına: kasa-api yazın

5) Web editor alanına yandaki YAML içeriğini yapıştırın

6) "Deploy the stack" butonuna basın

7) Kurulum tamamlandığında:
   http://SUNUCU_IP:3000/health adresini test edin''';}

  String _linuxStep2Manual() {
    return '''1) Proje klasörü oluşturun:
   mkdir -p ~/kasa-api && cd ~/kasa-api

2) stack.yml dosyası oluşturun:
   nano stack.yml
   (Yukarıdaki YAML içeriğini yapıştırın, Ctrl+X, Y, Enter)

3) Container'ı başlatın:
   docker compose -f stack.yml up -d

4) Logları kontrol edin:
   docker logs -f kasa-api

5) Sağlık kontrolü:
   curl http://localhost:3000/health''';}

  String _linuxStep3IpAddress() {
    return '''Terminalde şu komutlardan birini çalıştırın:

► IP adreslerini listele:
   ip addr | grep "inet "

► Sadece IP adresi:
   hostname -I

► Alternatif komut:
   ifconfig | grep "inet "

WiFi bağlantısı kullanıyorsanız:
   iwconfig

Not: Telefonunuzla aynı ağda olduğunuzdan emin olun!''';}

  String _linuxStep4Test() {
    return '''Telefonunuzla aynı WiFi ağındaysanız:

1) Bilgisayarınızda tarayıcıda test edin:
   http://[BILGISAYAR_IP]:3000/health

2) Sağlıklı yanıt örneği:
   {"ok":true,"dbPath":"/app/data/tasarimpass.db"}

3) Güvenlik duvarı ayarları:
   # UFW kullanıyorsanız:
   sudo ufw allow 3000/tcp

   # Firewalld kullanıyorsanız:
   sudo firewall-cmd --add-port=3000/tcp --permanent
   sudo firewall-cmd --reload

Başarılı! Şimdi telefonunuzda bağlantıyı kurabilirsiniz.''';
  }

  String _windowsBackupScript() {
    return [
      r'$source = Join-Path (Get-Location) "data\tasarimpass.db"',
      r'$target = "D:\KasaBackups"',
      r'New-Item -ItemType Directory -Force -Path $target | Out-Null',
      r'$name = "tasarimpass-{0:yyyyMMdd-HHmm}.db" -f (Get-Date)',
      r'Copy-Item -Path $source -Destination (Join-Path $target $name) -Force',
    ].join('\n');
  }

  String _linuxBackupCommand() {
    return 'docker cp kasa-api:/app/data/tasarimpass.db ./backup-\$(date +%Y%m%d-%H%M).db';
  }

  Widget _stepIndicator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Row(
        children: [
          for (int i = 0; i < 5; i++) ...[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: i <= _step
                    ? const Color(0xFF7C4DFF)
                    : const Color(0xFF2C2C38),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: i <= _step ? Colors.white : Colors.white54,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            if (i < 4)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: i < _step
                      ? const Color(0xFF7C4DFF)
                      : const Color(0xFF2C2C38),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _codeBlock(String title, String code) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF16161E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2C2C38)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => _copyText(code),
                  icon: const Icon(Icons.copy, color: Colors.white70, size: 18),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: SelectableText(
              code,
              style: const TextStyle(
                color: Color(0xFFE5E7EB),
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeStep() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  
                  // Logo with glow effect
                  Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C4DFF), Color(0xFF448AFF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C4DFF).withValues(alpha: 0.5),
                          blurRadius: 40,
                          spreadRadius: 10,
                        ),
                        BoxShadow(
                          color: const Color(0xFF448AFF).withValues(alpha: 0.3),
                          blurRadius: 60,
                          spreadRadius: 20,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Image.asset(
                          'assets/Beyaz.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 30),
                  
                  // Title
                  const Text(
                    'TasarimPass',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7C4DFF).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF7C4DFF).withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Text(
                      'KURULUM SIHIRBAZI',
                      style: TextStyle(
                        color: Color(0xFF7C4DFF),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // IP Adresi Uyarısı - Logonun hemen altında
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.info_outline, color: Colors.orange.shade400, size: 22),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Kurulum tamamlanmadan\nIP adresi görüntülenmez',
                            style: TextStyle(
                              color: Colors.orange.shade300,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Features
                  _buildFeatureItem(
                    icon: Icons.cloud_off,
                    title: 'Tamamen Yerel',
                    description: 'Verileriniz sadece kendi cihazlarınızda kalır. Bulut yok, ücret yok.',
                  ),
                  const SizedBox(height: 16),
                  _buildFeatureItem(
                    icon: Icons.security,
                    title: 'Güvenli Depolama',
                    description: 'AES-256 şifreleme ile şifreleriniz güvende.',
                  ),
                  const SizedBox(height: 16),
                  _buildFeatureItem(
                    icon: Icons.sync,
                    title: 'Otomatik Senkronizasyon',
                    description: 'Telefonunuz ve bilgisayarınız arasında anında senkronizasyon.',
                  ),
                  const SizedBox(height: 16),
                  _buildFeatureItem(
                    icon: Icons.fingerprint,
                    title: 'Biyometrik Kilit',
                    description: 'Parmak izi veya yüz tanıma ile hızlı ve güvenli erişim.',
                  ),
                  
                  const SizedBox(height: 32),
                  
                  Text(
                    'Bu adımlarda yerel API sunucunuzu hazırlayıp telefonla bağlantıyı tamamlayacaksınız.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 14,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  
                  // GitHub Linki
                  InkWell(
                    onTap: () => _copyText('https://github.com/tasarimmkurdu/Tasar-mPass'),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1A20),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF2C2C38)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.code, color: Colors.white70, size: 18),
                          const SizedBox(width: 8),
                          const Text(
                            'github.com/tasarimmkurdu/Tasar-mPass',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.copy, color: Colors.white.withValues(alpha: 0.4), size: 14),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _nextStep,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7C4DFF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Başlayalım',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFeatureItem({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2C2C38)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF7C4DFF).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF7C4DFF), size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _platformCard({
    required InstallationPlatform platform,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = platform == _platform;
    return InkWell(
      onTap: () {
        setState(() => _platform = platform);
        _markConnectionDirty();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF7C4DFF).withValues(alpha: 0.15)
              : const Color(0xFF1A1A20),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF7C4DFF) : const Color(0xFF2C2C38),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? const Color(0xFF7C4DFF) : Colors.white70),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65)),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle, color: Color(0xFF7C4DFF)),
          ],
        ),
      ),
    );
  }

  Widget _buildPlatformStep() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Isletim Sistemi Secin',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Kurulum komutlari sectiginiz platforma gore gosterilecek.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                ),
                const SizedBox(height: 18),
                _platformCard(
                  platform: InstallationPlatform.windows,
                  icon: Icons.desktop_windows_outlined,
                  title: 'Windows',
                  subtitle: 'Node.js ile kurulum.',
                ),
                const SizedBox(height: 10),
                _platformCard(
                  platform: InstallationPlatform.linux,
                  icon: Icons.dns_outlined,
                  title: 'Linux / ZimaOS / Docker',
                  subtitle: 'Docker Compose veya Portainer Stack ile kurulum.',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Row(
              children: [
                TextButton(onPressed: _prevStep, child: const Text('Geri')),
                const Spacer(),
                ElevatedButton(onPressed: _nextStep, child: const Text('Devam')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstallStep() {
    // Windows için klasik görünüm, Linux için tab yapısı
    if (_platform == InstallationPlatform.windows) {
      return _buildWindowsInstallStep();
    }
    return _buildLinuxInstallStep();
  }

  Widget _buildWindowsInstallStep() {
    return SafeArea(
      child: DefaultTabController(
        length: 6,
        child: Column(
          children: [
            Expanded(
              child: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Windows Kurulumu',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Adımları takip ederek Windows bilgisayarınızda sunucu kurun.',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabBarDelegate(
                      TabBar(
                        isScrollable: true,
                        labelColor: const Color(0xFF7C4DFF),
                        unselectedLabelColor: Colors.white54,
                        indicatorColor: const Color(0xFF7C4DFF),
                        tabs: const [
                          Tab(icon: Icon(Icons.download), text: '1. Node.js'),
                          Tab(icon: Icon(Icons.folder_open), text: '2. Klasör'),
                          Tab(icon: Icon(Icons.code), text: '3. Kod'),
                          Tab(icon: Icon(Icons.settings), text: '4. Kurulum'),
                          Tab(icon: Icon(Icons.play_arrow), text: '5. Başlat'),
                          Tab(icon: Icon(Icons.network_check), text: '6. IP'),
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    // Tab 1: Node.js
                    _buildTabContent(
                      title: 'Node.js Kurulumu',
                      description: 'Öncelikle Node.js\'i indirip kurun.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _windowsStep1NodeJs()},
                      ],
                    ),
                    // Tab 2: Proje Klasörü
                    _buildTabContent(
                      title: 'Proje Klasörü',
                      description: 'Sunucu dosyaları için klasör hazırlayın.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _windowsStep2Project()},
                      ],
                    ),
                    // Tab 3: Server Kodu
                    _buildTabContent(
                      title: 'Server.js Kodu',
                      description: 'Bu kodu kopyalayıp server.js olarak kaydedin.',
                      codeBlocks: [
                        {'title': 'server.js (Kopyalayıp kaydedin)', 'content': _windowsStep3ServerCode()},
                      ],
                    ),
                    // Tab 4: Bağımlılıklar
                    _buildTabContent(
                      title: 'Bağımlılıkları Yükleyin',
                      description: 'Gerekli Node.js modüllerini yükleyin.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _windowsStep4Dependencies()},
                      ],
                    ),
                    // Tab 5: Sunucuyu Başlat
                    _buildTabContent(
                      title: 'Sunucuyu Başlatın',
                      description: 'Artık sunucunuzu çalıştırabilirsiniz.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _windowsStep5Start()},
                      ],
                    ),
                    // Tab 6: IP Bulma
                    _buildTabContent(
                      title: 'IP Adresinizi Bulun',
                      description: 'Telefonunuzla bağlantı için IP adresinizi öğrenin.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _windowsStep6IpAddress()},
                        {'title': 'Yedekleme (İsteğe Bağlı)', 'content': _windowsBackupScript()},
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  TextButton(onPressed: _prevStep, child: const Text('Geri')),
                  const Spacer(),
                  ElevatedButton(onPressed: _nextStep, child: const Text('Devam')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinuxInstallStep() {
    return SafeArea(
      child: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            Expanded(
              child: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Linux / Docker Kurulumu',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Kurulum yöntemini seçin ve adımları takip edin.',
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _TabBarDelegate(
                      TabBar(
                        isScrollable: true,
                        labelColor: const Color(0xFF7C4DFF),
                        unselectedLabelColor: Colors.white54,
                        indicatorColor: const Color(0xFF7C4DFF),
                        tabs: const [
                          Tab(icon: Icon(Icons.dns), text: 'Portainer'),
                          Tab(icon: Icon(Icons.terminal), text: 'Manuel'),
                          Tab(icon: Icon(Icons.network_check), text: 'IP Bulma'),
                          Tab(icon: Icon(Icons.check_circle), text: 'Test'),
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  children: [
                    // Tab 1: Portainer Stack
                    _buildTabContent(
                      title: 'Portainer Stack Kurulumu (Önerilen)',
                      description: 'Portainer kullanarak tek tıkla kurulum yapın.',
                      codeBlocks: [
                        {'title': 'stack.yml (Kopyalayıp yapıştırın)', 'content': _linuxStackYaml()},
                        {'title': 'Adımlar', 'content': _linuxStep1Portainer()},
                      ],
                    ),
                    // Tab 2: Manuel Kurulum
                    _buildTabContent(
                      title: 'Manuel Docker Compose Kurulumu',
                      description: 'Terminal üzerinden manuel kurulum yapın.',
                      codeBlocks: [
                        {'title': 'Adımlar', 'content': _linuxStep2Manual()},
                      ],
                    ),
                    // Tab 3: IP Bulma
                    _buildTabContent(
                      title: 'IP Adresinizi Öğrenin',
                      description: 'Telefonunuzla bağlantı için IP adresinizi bulun.',
                      codeBlocks: [
                        {'title': 'Komutlar', 'content': _linuxStep3IpAddress()},
                      ],
                    ),
                    // Tab 4: Test
                    _buildTabContent(
                      title: 'Bağlantıyı Test Edin',
                      description: 'Kurulumun çalıştığını doğrulayın.',
                      codeBlocks: [
                        {'title': 'Test Adımları', 'content': _linuxStep4Test()},
                        {'title': 'Yedekleme (İsteğe Bağlı)', 'content': _linuxBackupCommand()},
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  TextButton(onPressed: _prevStep, child: const Text('Geri')),
                  const Spacer(),
                  ElevatedButton(onPressed: _nextStep, child: const Text('Devam')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent({
    required String title,
    required String description,
    required List<Map<String, String>> codeBlocks,
  }) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A20),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF7C4DFF).withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...codeBlocks.expand((block) => [
          _codeBlock(block['title']!, block['content']!),
          const SizedBox(height: 12),
        ]),
      ],
    );
  }

  Widget _buildConnectionStep() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Sunucu Baglantisi',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Host/IP ve port bilgilerini girip baglantiyi test edin.',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.72)),
                ),
                const SizedBox(height: 12),
                
                // IP Adresi Bulma Talimatı
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A1A20),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2C2C38)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.lightbulb_outline, color: Colors.amber.withValues(alpha: 0.8), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'IP Adresi Nasıl Bulunur?',
                            style: TextStyle(
                              color: Colors.amber.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _platform == InstallationPlatform.windows
                            ? '1. CMD veya PowerShell açın\n2. ipconfig yazın\n3. "IPv4 Address" değerini not edin'
                            : '1. Terminal açın\n2. ip addr yazın\n3. "inet" ile başlayan değeri not edin',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _isQuickScanRunning ? null : _quickScan,
                  icon: _isQuickScanRunning
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(_isQuickScanRunning ? 'Taraniyor...' : 'Hizli Tara'),
                ),
                if (_foundServers.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: _foundServers
                        .map(
                          (ip) => ActionChip(
                            label: Text(ip),
                            onPressed: () {
                              _hostController.text = ip;
                            },
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _hostController,
                  decoration: const InputDecoration(
                    labelText: 'Host / IP',
                    hintText: 'Ornek: 192.168.1.131',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _portController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Port',
                    hintText: '3000',
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('HTTPS kullan'),
                  subtitle: Text(
                    'Sadece sertifika yapilandirdiysaniz acin.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                  value: _useHttps,
                  onChanged: (v) {
                    setState(() => _useHttps = v);
                    _markConnectionDirty();
                  },
                ),
                if (_statusMessage.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _statusColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _statusMessage,
                      style: TextStyle(color: _statusColor, height: 1.35),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _testing ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.health_and_safety_outlined),
                  label: const Text('Baglantiyi Test Et'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Row(
              children: [
                TextButton(onPressed: _prevStep, child: const Text('Geri')),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: (_connectionValidated && !_saving) ? _saveSetup : null,
                  icon: _saving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check),
                  label: Text(_saving ? 'Kaydediliyor...' : 'Kaydet ve Bitir'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessStep() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Spacer(),
            const Icon(Icons.check_circle, color: Colors.green, size: 84),
            const SizedBox(height: 16),
            const Text(
              'Kurulum Tamamlandi',
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _buildBaseUrlFromInputs(),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.8),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A20),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF7C4DFF).withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.fingerprint, color: Color(0xFF7C4DFF)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Biyometrik Doğrulama',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Uygulama parmak izi/yüz tanıma destekliyor.',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () async {
                  // Kurulum tamamlandığını tekrar işaretle (güvenlik için)
                  await AuthService.completeSetup(
                    serverBaseUrl: _buildBaseUrlFromInputs(),
                  );
                  // Ana sayfaya git
                  if (mounted) {
                    Navigator.pushReplacementNamed(context, '/home');
                  }
                },
                child: const Text('Devam Et'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmExitIfIncomplete() async {
    if (!widget.forceCompletion || _step == 4) {
      return true;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A20),
        title: const Text(
          'Kurulumdan Cik',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Kurulum tamamlanmadan cikarsaniz uygulamaya devam edemezsiniz. Yine de cikmak istiyor musunuz?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgec'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Cik'),
          ),
        ],
      ),
    );

    return shouldExit ?? false;
  }

  Future<void> _handleForcedExitPressed() async {
    final shouldExit = await _confirmExitIfIncomplete();
    if (!shouldExit || !mounted) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.forceCompletion || _step == 4,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldExit = await _confirmExitIfIncomplete();
        if (!shouldExit || !mounted) return;
        Navigator.of(this.context).pop(false);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E11),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0E0E11),
          title: const Text('Kurulum Sihirbazi'),
          leading: widget.forceCompletion && _step < 4
              ? IconButton(
                  onPressed: _handleForcedExitPressed,
                  icon: const Icon(Icons.close),
                )
              : null,
          automaticallyImplyLeading: !widget.forceCompletion,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: _stepIndicator(),
          ),
        ),
        body: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _buildWelcomeStep(),
            _buildPlatformStep(),
            _buildInstallStep(),
            _buildConnectionStep(),
            _buildSuccessStep(),
          ],
        ),
      ),
    );
  }
}
// TabBar için SliverPersistentHeaderDelegate
class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _TabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: const Color(0xFF0E0E11),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) => false;
}

