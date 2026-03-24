// MasterKeyService Extension for Remember Me & Logout
// Geçici çözüm olarak ayrı dosya

import 'package:shared_preferences/shared_preferences.dart';

class MasterKeyServiceExt {
  static const String _rememberMeKey = 'master_key_remember_me_v1';
  static const String _cachedSessionKey = 'master_key_cached_session_v1';
  
  static Future<bool> isRememberMeEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberMeKey) ?? true;
  }
  
  static Future<void> setRememberMe(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberMeKey, value);
  }
  
  static Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    // Session'ı temizle
    await prefs.remove(_cachedSessionKey);
    // Cihaz kayıt durumunu sıfırla (24 kelimeyi silme, sadece session'ı sonlandır)
    await prefs.remove('device_registered_v1');
    await prefs.remove('paired_devices_v1');
    // Master key session'ı da temizle
    await prefs.remove('master_key_session_v1');
    await prefs.remove('master_key_session_at_v1');
    // Şifre cache'ini de temizle (GÜVENLİK: başka kullanıcı görmesin)
    await prefs.remove('local_password_cache_v1');
    await prefs.remove('autofill_cache_v1');
    await prefs.remove('pending_add_passwords_v1');
    await prefs.remove('pending_add_passwords_v2');
    await prefs.remove('pending_password_ops_v3');
  }
}
