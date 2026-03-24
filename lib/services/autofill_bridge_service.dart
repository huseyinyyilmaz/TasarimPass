import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AutofillBridgeService {
  static const MethodChannel _channel = MethodChannel('tasarimpass/autofill');
  static const String _cacheKey = 'autofill_cache_v1';
  static const String _pendingKey = 'autofill_pending_save_v1';

  static bool get isSupported => Platform.isAndroid;

  static Future<bool> isAutofillEnabled() async {
    if (!isSupported) return false;
    try {
      final enabled = await _channel.invokeMethod<bool>('isAutofillServiceEnabled');
      return enabled == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAutofillSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('openAutofillSettings');
    } catch (_) {}
  }

  static Future<void> writeAutofillCache(List<Map<String, dynamic>> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, jsonEncode(entries));
  }

  static Future<List<Map<String, dynamic>>> getPendingCaptures() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <Map<String, dynamic>>[];
    }

    final parsed = <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final row in decoded.whereType<Map>()) {
          final map = Map<String, dynamic>.from(row);
          final username = (map['username'] ?? '').toString().trim();
          final password = (map['password'] ?? '').toString();
          if (password.isEmpty) continue;
          parsed.add(<String, dynamic>{
            'title': (map['title'] ?? '').toString(),
            'username': username,
            'password': password,
            'domain': (map['domain'] ?? '').toString(),
            'sourcePackage': (map['sourcePackage'] ?? '').toString(),
            'capturedAt': map['capturedAt'],
            'id': map['id'] ?? DateTime.now().millisecondsSinceEpoch,
          });
        }
      }
    } catch (_) {}

    return parsed;
  }

  static Future<void> removePendingCapture(int id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.trim().isEmpty) return;

    try {
      final decoded = jsonDecode(raw) as List;
      final filtered = decoded.where((row) {
        if (row is! Map) return false;
        return row['id'] != id;
      }).toList();
      
      await prefs.setString(_pendingKey, jsonEncode(filtered));
    } catch (_) {}
  }

  static Future<void> clearPendingCaptures() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingKey);
  }
}
