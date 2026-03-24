import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';

/// Gerçek şifreleme servisi - AES-256-GCM
class CryptoServiceV2 {
  static bool _initialized = false;
  static Uint8List? _masterKey;
  
  static bool get isEnabled => _initialized && _masterKey != null;
  
  /// Master key ile servisi başlat
  static void initialize(Uint8List masterKey) {
    if (masterKey.length != 32) {
      throw ArgumentError('Master key 32 byte olmalıdır');
    }
    _masterKey = Uint8List.fromList(masterKey);
    _initialized = true;
  }
  
  /// Servisi sıfırla
  static void reset() {
    _masterKey = null;
    _initialized = false;
  }
  
  /// Veri şifrele
  static Future<String> encrypt(String plainText) async {
    if (!isEnabled) throw StateError('CryptoService başlatılmamış');
    
    final nonce = _randomBytes(12); // GCM için 12 byte nonce
    final algorithm = AesGcm.with256bits();
    
    final secretBox = await algorithm.encrypt(
      utf8.encode(plainText),
      secretKey: SecretKey(_masterKey!),
      nonce: nonce,
    );
    
    // Format: enc:v3:<base64_nonce>:<base64_cipher>:<base64_mac>
    final nonceB64 = base64Encode(secretBox.nonce);
    final cipherB64 = base64Encode(secretBox.cipherText);
    final macB64 = base64Encode(secretBox.mac.bytes);
    
    return 'enc:v3:$nonceB64:$cipherB64:$macB64';
  }
  
  /// Veri şifre çöz
  static Future<String> decrypt(String encryptedValue) async {
    if (!isEnabled) throw StateError('CryptoService başlatılmamış');
    if (!isEncrypted(encryptedValue)) return encryptedValue;
    
    final parts = encryptedValue.split(':');
    if (parts.length != 5 || parts[0] != 'enc' || parts[1] != 'v3') {
      throw Exception('Geçersiz şifreli veri formatı');
    }
    
    final nonce = base64Decode(parts[2]);
    final cipherText = base64Decode(parts[3]);
    final macBytes = base64Decode(parts[4]);
    
    final algorithm = AesGcm.with256bits();
    final secretBox = SecretBox(
      cipherText,
      nonce: nonce,
      mac: Mac(macBytes),
    );
    
    final clearBytes = await algorithm.decrypt(
      secretBox,
      secretKey: SecretKey(_masterKey!),
    );
    
    return utf8.decode(clearBytes);
  }
  
  /// Şifreli veri mi kontrol et
  static bool isEncrypted(String value) {
    return value.startsWith('enc:v3:');
  }
  
  /// Toplu şifreleme (liste)
  static Future<List<String>> encryptList(List<String> items) async {
    if (!isEnabled) return items;
    final results = <String>[];
    for (final item in items) {
      results.add(await encrypt(item));
    }
    return results;
  }
  
  /// Toplu şifre çözme (liste)
  static Future<List<String>> decryptList(List<String> items) async {
    if (!isEnabled) return items;
    final results = <String>[];
    for (final item in items) {
      results.add(await decrypt(item));
    }
    return results;
  }
  
  /// Rastgele byte üret
  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }
}
