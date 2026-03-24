import '../models/password_model.dart';

/// Şifre güvenlik analiz servisi
class SecurityAnalyzer {
  /// Şifre gücünü hesapla (0-100)
  static int calculateStrength(String password) {
    if (password.isEmpty) return 0;

    var score = 0;

    // Uzunluk kontrolü (max 40 puan)
    if (password.length >= 8) score += 10;
    if (password.length >= 12) score += 15;
    if (password.length >= 16) score += 15;

    // Karakter çeşitliliği (max 40 puan)
    if (RegExp(r'[a-z]').hasMatch(password)) score += 10;
    if (RegExp(r'[A-Z]').hasMatch(password)) score += 10;
    if (RegExp(r'[0-9]').hasMatch(password)) score += 10;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) score += 10;

    // Karmaşıklık bonusu (max 20 puan)
    final uniqueChars = password.split('').toSet().length;
    score += (uniqueChars / password.length * 20).round();

    // Yaygın şifre kontrolü (-30 puan)
    if (_isCommonPassword(password)) score -= 30;

    return score.clamp(0, 100);
  }

  /// Şifre seviyesini döndür
  static SecurityLevel getSecurityLevel(int strength) {
    if (strength >= 80) return SecurityLevel.strong;
    if (strength >= 60) return SecurityLevel.good;
    if (strength >= 40) return SecurityLevel.medium;
    if (strength >= 20) return SecurityLevel.weak;
    return SecurityLevel.critical;
  }

  /// Şifre güvenlik raporu oluştur
  static PasswordSecurityReport analyzePasswords(List<PasswordItem> items) {
    final activeItems = items.where((i) => !i.isDeleted).toList(growable: false);
    if (activeItems.isEmpty) {
      return PasswordSecurityReport(
        totalPasswords: 0,
        weakPasswords: 0,
        duplicatePasswords: 0,
        oldPasswords: 0,
        weakItems: const [],
        duplicateItems: const [],
        categoryCounts: const {},
        averageStrength: 0,
      );
    }

    final weakItems = <PasswordItem>[];
    for (final item in activeItems) {
      final strength = calculateStrength(item.password);
      if (strength < 40) {
        weakItems.add(item);
      }
    }

    final passwordMap = <String, List<PasswordItem>>{};
    for (final item in activeItems) {
      passwordMap.putIfAbsent(item.password, () => <PasswordItem>[]).add(item);
    }
    final duplicateItems = passwordMap.entries
        .where((entry) => entry.value.length > 1)
        .expand((entry) => entry.value)
        .toList(growable: false);

    final now = DateTime.now();
    final oldItems = activeItems.where((item) {
      final createdAt = item.createdAt;
      if (createdAt == null) return false;
      return now.difference(createdAt).inDays > 90;
    }).toList(growable: false);

    final categoryCounts = <String, int>{};
    for (final item in activeItems) {
      categoryCounts[item.category] = (categoryCounts[item.category] ?? 0) + 1;
    }

    final totalStrength = activeItems.fold<int>(
      0,
      (sum, item) => sum + calculateStrength(item.password),
    );
    final averageStrength = totalStrength / activeItems.length;

    return PasswordSecurityReport(
      totalPasswords: activeItems.length,
      weakPasswords: weakItems.length,
      duplicatePasswords: duplicateItems.length,
      oldPasswords: oldItems.length,
      weakItems: weakItems,
      duplicateItems: duplicateItems,
      categoryCounts: categoryCounts,
      averageStrength: averageStrength,
    );
  }

  /// Şifre kırma tahmini (saniye)
  static String estimateCrackTime(String password) {
    if (password.isEmpty) return 'Anında';

    var charsetSize = 0;
    if (RegExp(r'[a-z]').hasMatch(password)) charsetSize += 26;
    if (RegExp(r'[A-Z]').hasMatch(password)) charsetSize += 26;
    if (RegExp(r'[0-9]').hasMatch(password)) charsetSize += 10;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) charsetSize += 32;

    if (charsetSize == 0) return 'Anında';

    final combinations = BigInt.from(charsetSize).pow(password.length);
    final guessesPerSecond = BigInt.from(10000000000);
    final seconds = combinations ~/ guessesPerSecond;

    return _formatDuration(seconds);
  }

  static bool _isCommonPassword(String password) {
    final commonPasswords = {
      '123456',
      'password',
      '12345678',
      'qwerty',
      '123456789',
      'letmein',
      '1234567',
      'football',
      'iloveyou',
      'admin',
      'welcome',
      'monkey',
      'login',
      'abc123',
      '111111',
      '123123',
      'password123',
      '1234',
      'baseball',
      'qwertyuiop',
    };
    return commonPasswords.contains(password.toLowerCase());
  }

  static String _formatDuration(BigInt seconds) {
    if (seconds < BigInt.from(60)) return '${seconds}s';
    if (seconds < BigInt.from(3600)) return '${seconds ~/ BigInt.from(60)} dk';
    if (seconds < BigInt.from(86400)) return '${seconds ~/ BigInt.from(3600)} sa';
    if (seconds < BigInt.from(31536000)) return '${seconds ~/ BigInt.from(86400)} gün';
    if (seconds < BigInt.from(3153600000)) {
      return '${seconds ~/ BigInt.from(31536000)} yıl';
    }
    return '${seconds ~/ BigInt.from(31536000000)} asır';
  }

  /// Şifre ipuçları
  static List<String> getPasswordTips(String password) {
    final tips = <String>[];

    if (password.length < 12) {
      tips.add('En az 12 karakter kullanın');
    }
    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      tips.add('Büyük harf ekleyin');
    }
    if (!RegExp(r'[a-z]').hasMatch(password)) {
      tips.add('Küçük harf ekleyin');
    }
    if (!RegExp(r'[0-9]').hasMatch(password)) {
      tips.add('Rakam ekleyin');
    }
    if (!RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      tips.add('Özel karakter ekleyin (!@#\$%^&*)');
    }
    if (_isCommonPassword(password)) {
      tips.add('Yaygın şifrelerden kaçının');
    }

    return tips;
  }
}

enum SecurityLevel {
  critical,
  weak,
  medium,
  good,
  strong,
}

extension SecurityLevelExtension on SecurityLevel {
  String get label {
    switch (this) {
      case SecurityLevel.critical:
        return 'Kritik';
      case SecurityLevel.weak:
        return 'Zayıf';
      case SecurityLevel.medium:
        return 'Orta';
      case SecurityLevel.good:
        return 'İyi';
      case SecurityLevel.strong:
        return 'Güçlü';
    }
  }

  int get color {
    switch (this) {
      case SecurityLevel.critical:
        return 0xFFFF1744;
      case SecurityLevel.weak:
        return 0xFFFF5722;
      case SecurityLevel.medium:
        return 0xFFFF9800;
      case SecurityLevel.good:
        return 0xFF8BC34A;
      case SecurityLevel.strong:
        return 0xFF4CAF50;
    }
  }
}
