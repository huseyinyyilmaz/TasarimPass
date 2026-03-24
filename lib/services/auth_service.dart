import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cryptography/cryptography.dart';
import 'server_config_service.dart';

/// Kimlik doğrulama servisi
/// - PIN kodu yönetimi
/// - Biyometrik doğrulama (parmak izi/yüz tanıma)
class AuthService {
  static final LocalAuthentication _localAuth = LocalAuthentication();
  static final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 100000,
    bits: 256,
  );
  
  // Storage Keys
  static const String _pinHashKey = 'auth_pin_hash';
  static const String _pinSaltKey = 'auth_pin_salt';
  static const String _biometricEnabledKey = 'auth_biometric_enabled';
  static const String _firstLaunchKey = 'app_first_launch';
  static const String _setupCompletedKey = 'app_setup_completed';
  static const String _serverUrlKey = 'api_base_url';

  // ============ Setup & First Launch ============
  
  /// Uygulama ilk kez mi çalışıyor?
  static Future<bool> isFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_firstLaunchKey) ?? true;
  }
  
  /// Kurulum tamamlandı mı?
  static Future<bool> isSetupCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    final legacyCompleted = prefs.getBool(_setupCompletedKey) ?? false;
    if (legacyCompleted) return true;

    final legacyServerUrl = (prefs.getString(_serverUrlKey) ?? '').trim();
    if (legacyServerUrl.isNotEmpty) {
      await prefs.setBool(_firstLaunchKey, false);
      await prefs.setBool(_setupCompletedKey, true);
      return true;
    }

    final snapshot = await ServerConfigService.loadSnapshot();
    final configCompleted = snapshot.wizardCompleted;
    if (configCompleted) {
      await prefs.setBool(_firstLaunchKey, false);
      await prefs.setBool(_setupCompletedKey, true);
    }
    return configCompleted;
  }
  
  /// İlk kurulumu tamamla
  static Future<void> completeSetup({String? serverBaseUrl}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_firstLaunchKey, false);
    await prefs.setBool(_setupCompletedKey, true);

    String normalizedUrl = (serverBaseUrl ?? '').trim();
    if (normalizedUrl.isEmpty) {
      final legacyUrl = (prefs.getString(_serverUrlKey) ?? '').trim();
      if (legacyUrl.isNotEmpty) {
        normalizedUrl = legacyUrl;
      } else {
        final snapshot = await ServerConfigService.loadSnapshot();
        if (snapshot.wizardCompleted) {
          normalizedUrl = snapshot.baseUrl.trim();
        }
      }
    }

    if (normalizedUrl.isNotEmpty) {
      await prefs.setString(_serverUrlKey, normalizedUrl);
    }
  }
  
  /// Sunucu URL'si ayarlandı mı?
  static Future<bool> hasServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final snapshot = await ServerConfigService.loadSnapshot();
    if (snapshot.wizardCompleted && snapshot.baseUrl.trim().isNotEmpty) {
      await prefs.setString(_serverUrlKey, snapshot.baseUrl);
      return true;
    }

    final legacyUrl = (prefs.getString(_serverUrlKey) ?? '').trim();
    return legacyUrl.isNotEmpty;
  }

  // ============ PIN Management ============
  
  /// PIN ayarlandı mı?
  static Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinHashKey) != null;
  }
  
  /// Yeni PIN ayarla
  static Future<void> setPin(String pin) async {
    if (pin.length < 4 || pin.length > 8) {
      throw ArgumentError('PIN 4-8 haneli olmalıdır');
    }
    
    final salt = _generateSalt();
    final hash = await _hashPin(pin, salt);
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinHashKey, hash);
    await prefs.setString(_pinSaltKey, salt);
  }
  
  /// PIN doğrula
  static Future<bool> verifyPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    final storedHash = prefs.getString(_pinHashKey);
    final salt = prefs.getString(_pinSaltKey);
    
    if (storedHash == null || salt == null) return false;
    
    final hash = await _hashPin(pin, salt);
    return hash == storedHash;
  }
  
  /// PIN'i değiştir (eski PIN gerektirir)
  static Future<bool> changePin(String oldPin, String newPin) async {
    if (!await verifyPin(oldPin)) return false;
    await setPin(newPin);
    return true;
  }
  
  /// PIN'i kaldır
  static Future<void> removePin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinHashKey);
    await prefs.remove(_pinSaltKey);
  }

  // ============ Biometric Auth ============
  
  /// Cihaz biyometrik destekliyor mu?
  static Future<bool> isDeviceSupported() async {
    try {
      return await _localAuth.isDeviceSupported();
    } catch (e) {
      return false;
    }
  }
  
  /// Biyometrik sensörler var mı?
  static Future<bool> canCheckBiometrics() async {
    try {
      return await _localAuth.canCheckBiometrics;
    } catch (e) {
      return false;
    }
  }
  
  /// Kayıtlı biyometrikler var mı?
  static Future<bool> hasBiometricsEnrolled() async {
    try {
      final available = await _localAuth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (e) {
      return false;
    }
  }
  
  /// Biyometrik doğrulama aktif mi?
  static Future<bool> isBiometricEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_biometricEnabledKey) ?? false;
  }
  
  /// Biyometrik doğrulamayı aç/kapat
  static Future<void> setBiometricEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricEnabledKey, enabled);
  }
  
  /// Biyometrik doğrulama yap
  static Future<bool> authenticateWithBiometrics({
    String localizedReason = 'Kimliğinizi doğrulayın',
    bool useErrorDialogs = true,
    bool stickyAuth = false,
  }) async {
    try {
      final available = await _localAuth.getAvailableBiometrics();
      if (available.isEmpty) return false;
      
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: localizedReason,
        options: AuthenticationOptions(
          useErrorDialogs: useErrorDialogs,
          stickyAuth: stickyAuth,
          biometricOnly: false,
        ),
      );
      return didAuthenticate;
    } on PlatformException catch (e) {
      debugPrint('Biometric auth error: $e');
      return false;
    } catch (e) {
      debugPrint('Unexpected biometric error: $e');
      return false;
    }
  }
  
  /// Sadece biyometrik doğrulama (PIN olmadan)
  static Future<bool> authenticateWithBiometricOnly({
    String localizedReason = 'Kimliğinizi doğrulayın',
  }) async {
    try {
      final bool didAuthenticate = await _localAuth.authenticate(
        localizedReason: localizedReason,
        options: const AuthenticationOptions(
          useErrorDialogs: true,
          stickyAuth: false,
          biometricOnly: true,
        ),
      );
      return didAuthenticate;
    } catch (e) {
      return false;
    }
  }

  // ============ Combined Auth ============
  
  /// Herhangi bir kimlik dogrulama gerekli mi?
  static Future<bool> requiresAuth() async {
    final bioEnabled = await isBiometricEnabled();
    if (!bioEnabled) return false;

    final canUseBio = await canCheckBiometrics();
    final hasEnrolled = await hasBiometricsEnrolled();
    return canUseBio && hasEnrolled;
  }

  /// PIN devre disi: dogrulama sadece biyometrik ile yapilir.
  static Future<bool> authenticate({
    required BuildContext context,
    String reason = 'Kasaya erismek icin dogrulayin',
  }) async {
    if (!context.mounted) return false;

    // Legacy PIN varsa kaldir.
    if (await hasPin()) {
      await removePin();
    }

    final bioEnabled = await isBiometricEnabled();
    if (!bioEnabled) {
      return true;
    }

    final canUseBio = await canCheckBiometrics();
    final hasEnrolled = await hasBiometricsEnrolled();
    if (!canUseBio || !hasEnrolled) {
      return false;
    }

    return authenticateWithBiometrics(
      localizedReason: reason,
    );
  }

  // ============ Private Helpers ============
  
  static String _generateSalt() {
    final random = List<int>.generate(32, (_) => DateTime.now().microsecond % 256);
    return base64Encode(random);
  }
  
  static Future<String> _hashPin(String pin, String salt) async {
    final pinBytes = utf8.encode(pin);
    final saltBytes = base64Decode(salt);
    
    final secretKey = await _pbkdf2.deriveKey(
      secretKey: SecretKey(pinBytes),
      nonce: saltBytes,
    );
    
    final hashBytes = await secretKey.extractBytes();
    return base64Encode(hashBytes);
  }
}

// Base64 helpers
String base64Encode(List<int> bytes) {
  return base64.encode(bytes);
}

List<int> base64Decode(String input) {
  return base64.decode(input);
}
