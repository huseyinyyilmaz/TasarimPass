import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Master key ve session yönetimi
class MasterKeyService {
  static const String _saltKey = 'master_key_salt_v1';
  static const String _verifierKey = 'master_key_verifier_v1';
  static const String _iterationsKey = 'master_key_iterations_v1';
  static const String _cachedSessionKey = 'master_key_cached_session_v1';
  static const String _pairedKeyListKey = 'master_key_paired_keys_v1';
  static const String _rememberMeKey = 'master_key_remember_me_v1';
  static const int _defaultIterations = 120000;
  static const int _maxPairedKeys = 8;

  static Uint8List? _sessionKey;

  static bool get hasSessionKey => _sessionKey != null;
  static Uint8List? get sessionKey => _sessionKey;

  /// Master key yapılandırılmış mı?
  static Future<bool> isConfigured() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_saltKey) && prefs.containsKey(_verifierKey);
  }

  /// Session'ı temizle
  static Future<void> clearSession() async {
    _sessionKey = null;
  }

  /// Beni hatırla durumunu kontrol et
  static Future<bool> isRememberMeEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? true; // Varsayılan true
  }

  /// Beni hatırla durumunu ayarla
  static Future<void> setRememberMe(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, value);
  }

  /// Çıkış yap - tüm session verilerini temizle (master key hariç)
  static Future<void> logout() async {
    _sessionKey = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedSessionKey);
    // Master key'i silmiyoruz, sadece session'ı sonlandırıyoruz
  }

  /// Session'ı cache'e kaydet
  static Future<void> _persistSessionKey(Uint8List key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cachedSessionKey, base64Encode(key));
  }

  /// Cache'den session'ı restore et
  static Future<bool> restoreSessionFromCache() async {
    if (_sessionKey != null) return true;
    
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cachedSessionKey);
    
    if (raw == null || raw.isEmpty) return false;
    
    try {
      final decoded = base64Decode(raw);
      if (decoded.length != 32) {
        await clearCachedSession();
        return false;
      }
      
      final verifierB64 = prefs.getString(_verifierKey);
      if (verifierB64 == null || verifierB64.isEmpty) {
        await clearCachedSession();
        return false;
      }
      
      final storedVerifier = base64Decode(verifierB64);
      final computedVerifier = await _buildVerifier(Uint8List.fromList(decoded));
      
      if (!listEquals(storedVerifier, computedVerifier)) {
        await clearCachedSession();
        return false;
      }
      
      _sessionKey = Uint8List.fromList(decoded);
      return true;
    } catch (_) {
      await clearCachedSession();
      return false;
    }
  }

  /// Cache'i temizle
  static Future<void> clearCachedSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cachedSessionKey);
  }

  /// Session varsa cache'e kaydet
  static Future<void> cacheCurrentSessionIfAny() async {
    final key = _sessionKey;
    if (key == null) return;
    await _persistSessionKey(key);
  }

  /// Eşleştirilmiş anahtarları al
  static Future<List<Uint8List>> getPairedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_pairedKeyListKey) ?? const <String>[];
    
    final out = <Uint8List>[];
    final seen = <String>{};
    
    for (final raw in rawList) {
      try {
        final key = base64Decode(raw.trim());
        if (key.length != 32) continue;
        
        final keyB64 = base64Encode(key);
        if (!seen.add(keyB64)) continue;
        
        out.add(Uint8List.fromList(key));
      } catch (_) {}
    }
    return out;
  }

  /// Anahtar sayısını al
  static Future<int> getPairedKeyCount() async {
    final keys = await getPairedKeys();
    return keys.length;
  }

  /// Tüm eşleştirilmiş anahtarları temizle
  static Future<void> clearPairedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pairedKeyListKey);
  }

  /// Pairing token export et
  static Future<String?> exportPairingToken() async {
    if (_sessionKey == null) {
      await restoreSessionFromCache();
    }
    
    final key = _sessionKey;
    if (key == null || key.length != 32) return null;
    
    final keyVersion = await _deriveKeyVersion(key);
    final payload = jsonEncode(<String, dynamic>{
      'v': 1,
      'k': base64Encode(key),
      'kv': keyVersion,
      't': DateTime.now().millisecondsSinceEpoch,
    });
    
    final encoded = base64UrlEncode(utf8.encode(payload)).replaceAll('=', '');
    return 'TPPAIR1.$encoded';
  }

  /// Pairing token import et
  static Future<bool> importPairingToken(String input) async {
    final compact = input.trim().replaceAll(RegExp(r'\s+'), '');
    if (!compact.startsWith('TPPAIR1.')) return false;
    
    final payloadB64 = compact.substring('TPPAIR1.'.length);
    if (payloadB64.isEmpty) return false;
    
    try {
      final decoded = utf8.decode(base64Url.decode(_padBase64(payloadB64)));
      final payload = jsonDecode(decoded);
      
      if (payload is! Map) return false;
      final keyB64 = (payload['k'] ?? '').toString().trim();
      if (keyB64.isEmpty) return false;
      
      final key = base64Decode(keyB64);
      if (key.length != 32) return false;
      
      final existing = await getPairedKeys();
      final current = _sessionKey;
      final next = <String>[];
      final seen = <String>{};
      
      void addKey(Uint8List value) {
        if (value.length != 32) return;
        final b64 = base64Encode(value);
        if (!seen.add(b64)) return;
        next.add(b64);
      }
      
      addKey(Uint8List.fromList(key));
      if (current != null && current.length == 32) {
        addKey(Uint8List.fromList(current));
      }
      for (final item in existing) {
        addKey(item);
      }
      
      if (next.isEmpty) return false;
      
      final limited = next.take(_maxPairedKeys).toList(growable: false);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_pairedKeyListKey, limited);
      
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Master key kurulumu (ilk kez)
  static Future<bool> setup(String password) async {
    if (password.isEmpty) return false;
    
    final salt = _randomBytes(16);
    final key = await _deriveKey(
      password: password,
      salt: salt,
      iterations: _defaultIterations,
    );
    
    final verifier = await _buildVerifier(key);
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_saltKey, base64Encode(salt));
    await prefs.setString(_verifierKey, base64Encode(verifier));
    await prefs.setInt(_iterationsKey, _defaultIterations);
    
    _sessionKey = key;
    await _persistSessionKey(key);
    return true;
  }

  /// Master key ile kilidi aç
  static Future<bool> unlock(String password) async {
    if (password.isEmpty) return false;
    
    final prefs = await SharedPreferences.getInstance();
    final saltB64 = prefs.getString(_saltKey);
    final verifierB64 = prefs.getString(_verifierKey);
    final iterations = prefs.getInt(_iterationsKey) ?? _defaultIterations;
    
    if (saltB64 == null || verifierB64 == null) return false;
    
    try {
      final salt = base64Decode(saltB64);
      final storedVerifier = base64Decode(verifierB64);
      
      final key = await _deriveKey(
        password: password,
        salt: salt,
        iterations: iterations,
      );
      
      final computedVerifier = await _buildVerifier(key);
      final isValid = listEquals(storedVerifier, computedVerifier);
      
      if (isValid) {
        _sessionKey = key;
        await _persistSessionKey(key);
      }
      
      return isValid;
    } catch (_) {
      return false;
    }
  }

  /// Şifre değiştir
  static Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final unlocked = await unlock(oldPassword);
    if (!unlocked) return false;
    return setup(newPassword);
  }

  /// Her şeyi sıfırla
  static Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saltKey);
    await prefs.remove(_verifierKey);
    await prefs.remove(_iterationsKey);
    await prefs.remove(_cachedSessionKey);
    await prefs.remove(_pairedKeyListKey);
    _sessionKey = null;
  }

  /// Anahtar versiyonu türet
  static Future<String> _deriveKeyVersion(Uint8List key) async {
    final digest = await Sha256().hash(<int>[
      ...key,
      ...utf8.encode(':Tasar�mPass-crypto-key-version-v2'),
    ]);
    final encoded = base64UrlEncode(digest.bytes).replaceAll('=', '');
    return encoded.substring(0, encoded.length < 16 ? encoded.length : 16);
  }

  /// PBKDF2 ile anahtar türet
  static Future<Uint8List> _deriveKey({
    required String password,
    required List<int> salt,
    required int iterations,
  }) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    
    final secretKey = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    
    return Uint8List.fromList(await secretKey.extractBytes());
  }

  /// Verifier oluştur
  static Future<Uint8List> _buildVerifier(Uint8List key) async {
    final verifierInput = <int>[
      ...key,
      ...utf8.encode(':Tasar�mPass-master-key-v1'),
    ];
    final digest = await Sha256().hash(verifierInput);
    return Uint8List.fromList(digest.bytes);
  }

  /// Base64 padding ekle
  static String _padBase64(String raw) {
    final mod = raw.length % 4;
    if (mod == 0) return raw;
    return raw.padRight(raw.length + (4 - mod), '=');
  }

  /// Rastgele byte üret
  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }
}
