class CryptoService {
  static bool get isEnabled => false;
  static bool get isEnvKeyEnabled => false;

  static bool isEncryptedValue(String value) => false;

  static Future<String> encryptForStorage(String plainText) async => plainText;

  static Future<String> decryptFromStorage(String value) async => value;

  static Future<String> decryptToPlainText(String value, {int maxDepth = 1}) async {
    return value;
  }
}
