import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// TOTP (Time-based One-Time Password) servisi
class TotpService {
  /// TOTP kodu üret
  static String generateTOTP({
    required String secret,
    int digits = 6,
    int period = 30,
  }) {
    try {
      // Base32 decode
      final key = _base32Decode(secret.toUpperCase().replaceAll(' ', ''));
      if (key == null) return '';

      // Zaman adımı hesapla
      final time = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final counter = time ~/ period;

      // HOTP hesapla
      return _generateHOTP(key: key, counter: counter, digits: digits);
    } catch (e) {
      return '';
    }
  }

  /// Kalan süreyi hesapla (saniye)
  static int getRemainingSeconds({int period = 30}) {
    final time = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return period - (time % period);
  }

  /// HOTP kodu üret
  static String _generateHOTP({
    required List<int> key,
    required int counter,
    required int digits,
  }) {
    // Counter'ı 8 byte'a dönüştür (big-endian)
    final counterBytes = ByteData(8);
    counterBytes.setUint64(0, counter);

    // HMAC-SHA1 hesapla
    final hmac = Hmac(sha1, key);
    final hash = hmac.convert(counterBytes.buffer.asUint8List()).bytes;

    // Dynamic truncation
    final offset = hash[hash.length - 1] & 0x0F;
    final binary = ((hash[offset] & 0x7F) << 24) |
        ((hash[offset + 1] & 0xFF) << 16) |
        ((hash[offset + 2] & 0xFF) << 8) |
        (hash[offset + 3] & 0xFF);

    // Modulo ile istenen basamak sayısına indir
    final otp = binary % pow(10, digits).toInt();
    return otp.toString().padLeft(digits, '0');
  }

  /// Base32 decode
  static List<int>? _base32Decode(String input) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final output = <int>[];
    var bits = 0;
    var value = 0;

    for (final char in input.toUpperCase().runes) {
      final index = alphabet.indexOf(String.fromCharCode(char));
      if (index == -1) continue;

      value = (value << 5) | index;
      bits += 5;

      if (bits >= 8) {
        output.add((value >> (bits - 8)) & 0xFF);
        bits -= 8;
      }
    }

    return output;
  }

  /// Base32 encode
  static String base32Encode(List<int> input) {
    const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final output = StringBuffer();
    var bits = 0;
    var value = 0;

    for (final byte in input) {
      value = (value << 8) | byte;
      bits += 8;

      while (bits >= 5) {
        output.write(alphabet[(value >> (bits - 5)) & 31]);
        bits -= 5;
      }
    }

    if (bits > 0) {
      output.write(alphabet[(value << (5 - bits)) & 31]);
    }

    return output.toString();
  }

  /// Rastgele TOTP secret oluştur
  static String generateSecret() {
    final random = Random.secure();
    final bytes = List<int>.generate(20, (_) => random.nextInt(256));
    return base32Encode(bytes);
  }

  /// TOTP URI oluştur (QR kod için)
  static String generateUri({
    required String issuer,
    required String accountName,
    required String secret,
    int digits = 6,
    int period = 30,
  }) {
    final params = {
      'secret': secret,
      'issuer': issuer,
      'algorithm': 'SHA1',
      'digits': digits.toString(),
      'period': period.toString(),
    };

    final query = params.entries
        .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
        .join('&');

    return 'otpauth://totp/${Uri.encodeComponent(issuer)}:${Uri.encodeComponent(accountName)}?$query';
  }

  /// Secret'ın geçerli olup olmadığını kontrol et
  static bool isValidSecret(String secret) {
    try {
      final decoded = _base32Decode(secret.toUpperCase().replaceAll(' ', ''));
      return decoded != null && decoded.length >= 10;
    } catch (e) {
      return false;
    }
  }
}
