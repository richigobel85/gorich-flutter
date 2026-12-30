import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

class VaultCrypto {
  static final _cipher = AesGcm.with256bits();
  static const int defaultIterations = 60000;

  static Pbkdf2 _pbkdf2(int iterations) => Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );

  static List<int> _randomBytes(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  static String generateRoomKey() => base64Encode(_randomBytes(32));

  static Future<String> encryptWithPassword(
      String plainJson, String password) async {
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final secretKey = await _pbkdf2(defaultIterations).deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    final box = await _cipher.encrypt(
      utf8.encode(plainJson),
      secretKey: secretKey,
      nonce: nonce,
    );
    return jsonEncode({
      'app': 'GoRich',
      'alg': 'AES-GCM-256',
      'iter': defaultIterations,
      'salt': base64Encode(salt),
      'iv': base64Encode(nonce),
      'data': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  static Future<String> decryptWithPassword(
      String encryptedJson, String password) async {
    final pkg = jsonDecode(encryptedJson) as Map<String, dynamic>;
    final iter = (pkg['iter'] as int?) ?? defaultIterations;
    final salt = base64Decode(pkg['salt'] as String);
    final nonce = base64Decode(pkg['iv'] as String);
    final rawData = base64Decode(pkg['data'] as String);

    List<int> cipherText;
    List<int> macBytes;
    if (pkg.containsKey('mac')) {
      cipherText = rawData;
      macBytes = base64Decode(pkg['mac'] as String);
    } else {
      // Web Crypto (PWA iPhone/Android) appends 16-byte GCM tag to cipherText
      cipherText = rawData.sublist(0, rawData.length - 16);
      macBytes = rawData.sublist(rawData.length - 16);
    }

    final secretKey = await _pbkdf2(iter).deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    final clear = await _cipher.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes)),
      secretKey: secretKey,
    );
    return utf8.decode(clear);
  }
}
