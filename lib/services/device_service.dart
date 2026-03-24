import 'dart:convert';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Cihaz kimlik ve kayıt yönetimi servisi
class DeviceService {
  static const String _deviceIdKey = 'device_id_v1';
  static const String _isRegisteredKey = 'device_registered_v1';
  static const String _pairedDevicesKey = 'paired_devices_v1';
  static const String _deviceNameKey = 'device_name_v1';
  
  static String? _cachedDeviceId;
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// Cihaz ID'sini al (yoksa oluştur)
  static Future<String> getDeviceId() async {
    if (_cachedDeviceId != null) return _cachedDeviceId!;
    
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString(_deviceIdKey);
    
    if (deviceId == null || deviceId.isEmpty) {
      // Yeni cihaz ID'si oluştur (UUID v4)
      deviceId = const Uuid().v4();
      await prefs.setString(_deviceIdKey, deviceId);
    }
    
    _cachedDeviceId = deviceId;
    return deviceId;
  }

  /// Cihaz adını al veya oluştur
  static Future<String> getDeviceName() async {
    final prefs = await SharedPreferences.getInstance();
    String? name = prefs.getString(_deviceNameKey);
    
    if (name != null && name.isNotEmpty) return name;
    
    // Cihaz bilgilerinden isim oluştur
    try {
      final info = await getDeviceInfo();
      name = '${info['brand'] ?? 'Bilinmeyen'} ${info['model'] ?? 'Cihaz'}';
      await prefs.setString(_deviceNameKey, name);
    } catch (e) {
      name = 'Cihaz ${await getDeviceId().then((id) => id.substring(0, 8))}';
    }
    
    return name;
  }

  /// Cihazın kayıtlı olup olmadığını kontrol et
  static Future<bool> isDeviceRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isRegisteredKey) ?? false;
  }

  /// Cihazı kayıtlı olarak işaretle
  static Future<void> markDeviceAsRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isRegisteredKey, true);
  }

  /// Cihaz kaydını kaldır (çıkış yapma durumunda)
  static Future<void> unregisterDevice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_isRegisteredKey, false);
  }

  /// Cihaz bilgilerini al
  static Future<Map<String, dynamic>> getDeviceInfo() async {
    Map<String, dynamic> info = {
      'platform': Platform.operatingSystem,
      'platformVersion': Platform.operatingSystemVersion,
    };
    
    try {
      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        info.addAll({
          'model': androidInfo.model,
          'brand': androidInfo.brand,
          'device': androidInfo.device,
          'manufacturer': androidInfo.manufacturer,
          'androidVersion': androidInfo.version.release,
          'sdkInt': androidInfo.version.sdkInt,
          'isPhysicalDevice': androidInfo.isPhysicalDevice,
        });
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        info.addAll({
          'model': iosInfo.model,
          'name': iosInfo.name,
          'systemName': iosInfo.systemName,
          'systemVersion': iosInfo.systemVersion,
          'isPhysicalDevice': iosInfo.isPhysicalDevice,
        });
      }
    } catch (e) {
      info['deviceInfoError'] = e.toString();
    }
    
    return info;
  }

  /// Cihazı tamamen sıfırla (güvenlik ihlali durumunda)
  static Future<void> resetDevice() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_deviceIdKey);
    await prefs.remove(_isRegisteredKey);
    await prefs.remove(_deviceNameKey);
    _cachedDeviceId = null;
  }

  /// Eşleştirilmiş cihaz listesini al (diğer cihazlar)
  static Future<List<Map<String, dynamic>>> getPairedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonStr = prefs.getString(_pairedDevicesKey);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    
    try {
      final List<dynamic> list = jsonDecode(jsonStr);
      return list.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (e) {
      return [];
    }
  }

  /// Eşleştirilmiş cihaz ekle/güncelle
  static Future<void> addPairedDevice(String deviceId, String deviceName) async {
    final prefs = await SharedPreferences.getInstance();
    final devices = await getPairedDevices();
    
    final existingIndex = devices.indexWhere((d) => d['id'] == deviceId);
    final deviceData = {
      'id': deviceId,
      'name': deviceName,
      'pairedAt': DateTime.now().toIso8601String(),
      'lastUsed': DateTime.now().toIso8601String(),
    };
    
    if (existingIndex >= 0) {
      devices[existingIndex] = deviceData;
    } else {
      devices.add(deviceData);
    }
    
    await prefs.setString(_pairedDevicesKey, jsonEncode(devices));
  }

  /// Tüm eşleştirilmiş cihazları temizle
  static Future<void> clearPairedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pairedDevicesKey);
  }
}
