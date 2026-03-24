import 'package:shared_preferences/shared_preferences.dart';

import '../utils/constants.dart';

enum InstallationPlatform { linux, windows }

class ServerAddressParts {
  const ServerAddressParts({
    required this.host,
    required this.port,
    required this.useHttps,
  });

  final String host;
  final int port;
  final bool useHttps;
}

class ServerSetupSnapshot {
  const ServerSetupSnapshot({
    required this.baseUrl,
    required this.platform,
    required this.wizardCompleted,
  });

  final String baseUrl;
  final InstallationPlatform platform;
  final bool wizardCompleted;
}

class ServerConfigService {
  static const String _baseUrlKey = 'server_base_url_v1';
  static const String _platformKey = 'server_platform_v1';
  static const String _wizardCompletedKey = 'setup_wizard_completed_v1';

  static String? _cachedBaseUrl;
  static InstallationPlatform? _cachedPlatform;
  static bool? _cachedWizardCompleted;
  static bool _initialized = false;

  static String get defaultBaseUrl => apiBaseUrl;

  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();
    _cachedBaseUrl = normalizeBaseUrl(
      prefs.getString(_baseUrlKey) ?? defaultBaseUrl,
    );
    _cachedPlatform = _parsePlatform(prefs.getString(_platformKey));
    _cachedWizardCompleted = prefs.getBool(_wizardCompletedKey) ?? false;
    _initialized = true;
  }

  static Future<String> getBaseUrl() async {
    await ensureInitialized();
    return _cachedBaseUrl ?? normalizeBaseUrl(defaultBaseUrl);
  }

  static Future<void> setBaseUrl(String rawBaseUrl) async {
    await ensureInitialized();
    final normalized = normalizeBaseUrl(rawBaseUrl);
    _cachedBaseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
  }

  static Future<InstallationPlatform> getPlatform() async {
    await ensureInitialized();
    return _cachedPlatform ?? InstallationPlatform.linux;
  }

  static Future<void> setPlatform(InstallationPlatform platform) async {
    await ensureInitialized();
    _cachedPlatform = platform;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_platformKey, platform.name);
  }

  static Future<bool> isWizardCompleted() async {
    await ensureInitialized();
    return _cachedWizardCompleted ?? false;
  }

  static Future<void> setWizardCompleted(bool completed) async {
    await ensureInitialized();
    _cachedWizardCompleted = completed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_wizardCompletedKey, completed);
  }

  static Future<ServerSetupSnapshot> loadSnapshot() async {
    await ensureInitialized();
    return ServerSetupSnapshot(
      baseUrl: await getBaseUrl(),
      platform: await getPlatform(),
      wizardCompleted: await isWizardCompleted(),
    );
  }

  static Future<void> reset() async {
    await ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_baseUrlKey);
    await prefs.remove(_platformKey);
    await prefs.remove(_wizardCompletedKey);
    _cachedBaseUrl = normalizeBaseUrl(defaultBaseUrl);
    _cachedPlatform = InstallationPlatform.linux;
    _cachedWizardCompleted = false;
  }

  static String buildBaseUrl({
    required String host,
    required int port,
    required bool useHttps,
  }) {
    var cleanedHost = host
        .trim()
        .replaceAll(RegExp(r'^https?://'), '')
        .split('/')
        .first
        .trim();
    if (cleanedHost.contains(':')) {
      final parsed = Uri.tryParse('http://$cleanedHost');
      if (parsed != null && parsed.host.trim().isNotEmpty) {
        cleanedHost = parsed.host.trim();
      }
    }
    if (_looksLikeIpv6Literal(cleanedHost)) {
      cleanedHost = '[${_unwrapIpv6Literal(cleanedHost)}]';
    }
    if (cleanedHost.isEmpty) {
      cleanedHost = Uri.parse(defaultBaseUrl).host;
    }
    final scheme = useHttps ? 'https' : 'http';
    return normalizeBaseUrl('$scheme://$cleanedHost:$port');
  }

  static ServerAddressParts parseBaseUrl(String rawBaseUrl) {
    final normalized = normalizeBaseUrl(rawBaseUrl);
    final uri = Uri.parse(normalized);
    return ServerAddressParts(
      host: uri.host,
      port: uri.hasPort ? uri.port : 3000,
      useHttps: uri.scheme == 'https',
    );
  }

  static String normalizeBaseUrl(String rawBaseUrl) {
    var value = rawBaseUrl.trim();
    if (value.isEmpty) value = defaultBaseUrl;
    if (!value.startsWith(RegExp(r'https?://'))) {
      if (_looksLikeIpv6Literal(value)) {
        value = 'http://[${_unwrapIpv6Literal(value)}]';
      } else {
        value = 'http://$value';
      }
    }

    final uri = Uri.tryParse(value);
    if (uri == null || uri.host.trim().isEmpty) {
      return _normalizeUri(Uri.parse(defaultBaseUrl));
    }
    return _normalizeUri(uri);
  }

  static String _normalizeUri(Uri uri) {
    final scheme = uri.scheme == 'https' ? 'https' : 'http';
    final host = uri.host.trim();
    final port = uri.hasPort ? uri.port : 3000;
    return Uri(
      scheme: scheme,
      host: host,
      port: port,
    ).toString().replaceFirst(RegExp(r'/$'), '');
  }

  static InstallationPlatform _parsePlatform(String? raw) {
    if (raw == InstallationPlatform.windows.name) {
      return InstallationPlatform.windows;
    }
    return InstallationPlatform.linux;
  }

  static bool _looksLikeIpv6Literal(String input) {
    final raw = _unwrapIpv6Literal(input.trim());
    return raw.contains(':') && RegExp(r'^[0-9a-fA-F:]+$').hasMatch(raw);
  }

  static String _unwrapIpv6Literal(String input) {
    var value = input.trim();
    if (value.startsWith('[') && value.endsWith(']') && value.length > 2) {
      value = value.substring(1, value.length - 1).trim();
    }
    return value;
  }
}
