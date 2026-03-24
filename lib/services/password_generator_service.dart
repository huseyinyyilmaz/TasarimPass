import 'dart:math';

/// Gelişmiş şifre üretici servisi
class PasswordGeneratorService {
  static const String _lowercase = 'abcdefghijklmnopqrstuvwxyz';
  static const String _uppercase = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _numbers = '0123456789';
  static const String _special = '!@#\$%^&*()_+-=[]{}|;:,.<>?';
  static const String _ambiguous = 'il1Lo0O';

  /// Şifre üret
  static String generate({
    int length = 16,
    bool includeUppercase = true,
    bool includeLowercase = true,
    bool includeNumbers = true,
    bool includeSpecial = true,
    bool excludeAmbiguous = false,
    bool requireAllTypes = true,
    String? customCharset,
  }) {
    if (length < 4) length = 4;
    if (length > 128) length = 128;

    // Karakter setini oluştur
    var charset = '';
    if (customCharset != null && customCharset.isNotEmpty) {
      charset = customCharset;
    } else {
      if (includeLowercase) charset += _lowercase;
      if (includeUppercase) charset += _uppercase;
      if (includeNumbers) charset += _numbers;
      if (includeSpecial) charset += _special;
    }

    if (charset.isEmpty) charset = _lowercase;

    // Belirsiz karakterleri çıkar
    if (excludeAmbiguous) {
      for (final char in _ambiguous.split('')) {
        charset = charset.replaceAll(char, '');
      }
    }

    final random = Random.secure();
    final buffer = StringBuffer();

    // Her türden en az bir karakter (eğer isteniyorsa)
    if (requireAllTypes && customCharset == null) {
      if (includeLowercase && _lowercase.split('').any((c) => charset.contains(c))) {
        buffer.write(_lowercase[random.nextInt(_lowercase.length)]);
      }
      if (includeUppercase && _uppercase.split('').any((c) => charset.contains(c))) {
        buffer.write(_uppercase[random.nextInt(_uppercase.length)]);
      }
      if (includeNumbers && _numbers.split('').any((c) => charset.contains(c))) {
        buffer.write(_numbers[random.nextInt(_numbers.length)]);
      }
      if (includeSpecial && _special.split('').any((c) => charset.contains(c))) {
        buffer.write(_special[random.nextInt(_special.length)]);
      }
    }

    // Kalan karakterleri rastgele seç
    final charsetList = charset.split('');
    while (buffer.length < length) {
      buffer.write(charsetList[random.nextInt(charsetList.length)]);
    }

    // Karıştır
    final chars = buffer.toString().split('')..shuffle(random);
    return chars.join();
  }

/// Hatırlanabilir şifre üret (Diceware tarzı)
  static String generateMemorable({
    int wordCount = 4,
    bool includeNumber = true,
    bool includeSpecial = true,
    String separator = '-',
  }) {
    final words = _selectRandomWords(wordCount);
    final random = Random.secure();

    if (includeNumber) {
      words.add(random.nextInt(100).toString());
    }

    if (includeSpecial) {
      final specials = '!@#\$%^&*'.split('');
      words.add(specials[random.nextInt(specials.length)]);
    }

    return words.join(separator);
  }

  /// PIN kodu üret
  static String generatePin({int length = 6}) {
    final random = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(random.nextInt(10));
    }
    return buffer.toString();
  }

  /// Rastgele kelime seç
  static List<String> _selectRandomWords(int count) {
    final random = Random.secure();
    final selected = <String>[];
    
    for (var i = 0; i < count; i++) {
      selected.add(_wordList[random.nextInt(_wordList.length)]);
    }
    
    return selected;
  }

  /// Şifre gücünü hesapla (entropy)
  static double calculateEntropy(String password) {
    if (password.isEmpty) return 0;

    var poolSize = 0;
    if (RegExp(r'[a-z]').hasMatch(password)) poolSize += 26;
    if (RegExp(r'[A-Z]').hasMatch(password)) poolSize += 26;
    if (RegExp(r'[0-9]').hasMatch(password)) poolSize += 10;
    if (RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) poolSize += 32;

    if (poolSize == 0) return 0;

    // Entropy = log2(poolSize ^ length) = length * log2(poolSize)
    return password.length * (poolSize.bitLength - 1);
  }

  /// Entropy'yi insan okunabilir formata çevir
  static String formatEntropy(double entropy) {
    if (entropy < 28) return 'Çok Zayıf (${entropy.toStringAsFixed(0)} bit)';
    if (entropy < 36) return 'Zayıf (${entropy.toStringAsFixed(0)} bit)';
    if (entropy < 60) return 'Orta (${entropy.toStringAsFixed(0)} bit)';
    if (entropy < 80) return 'Güçlü (${entropy.toStringAsFixed(0)} bit)';
    return 'Çok Güçlü (${entropy.toStringAsFixed(0)} bit)';
  }

  /// Varsayılan kelime listesi (Türkçe/İngilizce karışık)
  static const List<String> _wordList = [
    'akilli', 'bahar', 'cicek', 'deniz', 'evren', 'filiz', 'gunes', 'hayat',
    'irmak', 'jeans', 'kalem', 'liman', 'marti', 'nehir', 'okyanus', 'pazar',
    'radyo', 'sehir', 'tarla', 'ucurtma', 'vadi', 'yildiz', 'zaman', 'ada',
    'bulut', 'camlica', 'daglar', 'elma', 'firtina', 'gemi', 'harman', 'isim',
    'joker', 'kitap', 'lale', 'masal', 'nar', 'ormak', 'papatya', 'rüzgar',
    'saat', 'tepe', 'ufuk', 'vazo', 'yaprak', 'zeytin', 'altin', 'baz',
    'cadir', 'dost', 'engin', 'ferah', 'golge', 'harita', 'ilham', 'kader',
    'lazer', 'mercan', 'nokta', 'ogretmen', 'parlak', 'ritim', 'sabir', 'tas',
    'uzay', 'veri', 'web', 'yapi', 'zeka', 'api', 'beta', 'cache', 'data',
    'email', 'fire', 'grid', 'host', 'input', 'json', 'key', 'link', 'mouse',
    'node', 'object', 'pixel', 'query', 'root', 'server', 'token', 'user',
    'vector', 'widget', 'xml', 'yaml', 'zip', 'alpha', 'binary', 'code',
    'debug', 'ether', 'frame', 'gateway', 'hash', 'icon', 'java', 'kernel',
    'logic', 'module', 'network', 'output', 'packet', 'queue', 'router',
    'script', 'tcp', 'udp', 'virtual', 'wifi', 'xray', 'yield', 'zone',
  ];
}

/// Şifre üretici ayarları
class PasswordGeneratorSettings {
  int length;
  bool includeUppercase;
  bool includeLowercase;
  bool includeNumbers;
  bool includeSpecial;
  bool excludeAmbiguous;
  bool requireAllTypes;

  PasswordGeneratorSettings({
    this.length = 16,
    this.includeUppercase = true,
    this.includeLowercase = true,
    this.includeNumbers = true,
    this.includeSpecial = true,
    this.excludeAmbiguous = false,
    this.requireAllTypes = true,
  });

  Map<String, dynamic> toJson() => {
        'length': length,
        'includeUppercase': includeUppercase,
        'includeLowercase': includeLowercase,
        'includeNumbers': includeNumbers,
        'includeSpecial': includeSpecial,
        'excludeAmbiguous': excludeAmbiguous,
        'requireAllTypes': requireAllTypes,
      };

  factory PasswordGeneratorSettings.fromJson(Map<String, dynamic> json) {
    return PasswordGeneratorSettings(
      length: json['length'] ?? 16,
      includeUppercase: json['includeUppercase'] ?? true,
      includeLowercase: json['includeLowercase'] ?? true,
      includeNumbers: json['includeNumbers'] ?? true,
      includeSpecial: json['includeSpecial'] ?? true,
      excludeAmbiguous: json['excludeAmbiguous'] ?? false,
      requireAllTypes: json['requireAllTypes'] ?? true,
    );
  }
}
