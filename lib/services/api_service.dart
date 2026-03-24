import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'device_service.dart';
import 'server_config_service.dart';
import '../utils/constants.dart';

class ApiService {
  static Future<String> _resolveBaseUrl({String? baseUrlOverride}) async {
    if (baseUrlOverride != null && baseUrlOverride.trim().isNotEmpty) {
      return baseUrlOverride.trim();
    }
    return ServerConfigService.getBaseUrl();
  }

  static Future<Uri> _apiUri(
    String path, {
    Map<String, String>? queryParameters,
    String? baseUrlOverride,
  }) async {
    final baseToUse = await _resolveBaseUrl(baseUrlOverride: baseUrlOverride);
    final base = baseToUse.endsWith('/')
        ? baseToUse.substring(0, baseToUse.length - 1)
        : baseToUse;
    return Uri.parse('$base$path').replace(queryParameters: queryParameters);
  }

  static Future<Map<String, String>> _jsonHeaders() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };

    try {
      final deviceId = await DeviceService.getDeviceId();
      if (deviceId.trim().isNotEmpty) {
        headers['X-Device-Id'] = deviceId;
      }
    } catch (_) {}

    return headers;
  }

  static Future<bool> isServerAvailable({String? baseUrlOverride}) async {
    try {
      final uri = await _apiUri('/health', baseUrlOverride: baseUrlOverride);
      final res = await http.get(uri).timeout(const Duration(seconds: 3));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getPasswords({
    String? category,
  }) async {
    final query = <String, String>{};
    if (category != null &&
        category.trim().isNotEmpty &&
        category != categoryAll) {
      query['category'] = category.trim();
    }

    final uri = await _apiUri(
      '/passwords',
      queryParameters: query.isEmpty ? null : query,
    );
    final headers = await _jsonHeaders();

    final res = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    if (res.statusCode != 200) {
      throw Exception('API /passwords hatasi: HTTP ${res.statusCode}');
    }

    final decoded = jsonDecode(res.body);
    if (decoded is! List) return const [];

    return decoded
        .whereType<Map>()
        .map((raw) => Map<String, dynamic>.from(raw))
        .toList(growable: false);
  }

  static Future<int?> addPassword(Map<String, String> payload) async {
    final uri = await _apiUri('/passwords');
    final headers = await _jsonHeaders();

    final res = await http
        .post(
          uri,
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    if (res.statusCode != 201 && res.statusCode != 200) {
      return null;
    }

    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map) {
        final rawId = decoded['id'];
        if (rawId is int) return rawId;
        if (rawId is num) return rawId.toInt();
        if (rawId is String) return int.tryParse(rawId.trim());
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> updatePassword(int id, Map<String, String> payload) async {
    final uri = await _apiUri('/passwords/$id');
    final headers = await _jsonHeaders();

    final res = await http
        .put(
          uri,
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    return res.statusCode >= 200 && res.statusCode < 300;
  }

  static Future<bool> deletePassword(int id) async {
    final uri = await _apiUri('/passwords/$id');
    final headers = await _jsonHeaders();

    final res = await http
        .delete(uri, headers: headers)
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    return (res.statusCode >= 200 && res.statusCode < 300) ||
        res.statusCode == 404;
  }

  static Future<bool> restoreTrashItem(int id) async {
    final uri = await _apiUri('/trash/$id/restore');
    final headers = await _jsonHeaders();

    final res = await http
        .post(uri, headers: headers)
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    return res.statusCode >= 200 && res.statusCode < 300;
  }

  static Future<bool> deleteTrashItemPermanently(int id) async {
    final uri = await _apiUri('/trash/$id/permanent');
    final headers = await _jsonHeaders();

    final res = await http
        .delete(uri, headers: headers)
        .timeout(const Duration(seconds: apiTimeoutSeconds));

    return res.statusCode >= 200 && res.statusCode < 300;
  }
}
