import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Client-side password KDF for the MockAPI demo. Production authentication
/// still belongs on a trusted server; this only prevents storing raw passwords.
class PasswordHasher {
  static const int iterations = 120000;
  static const int _keyLength = 32;

  static String newSalt() {
    final random = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));
  }

  static Future<String> hash(String password, String salt) async {
    final key = utf8.encode(password);
    final saltBytes = base64Url.decode(salt);
    final mac = Hmac(sha256, key);
    final block = <int>[...saltBytes, 0, 0, 0, 1];
    var u = mac.convert(block).bytes;
    final result = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = mac.convert(u).bytes;
      for (var j = 0; j < _keyLength; j++) {
        result[j] ^= u[j];
      }
      if (i % 1024 == 0) await Future<void>.delayed(Duration.zero);
    }
    return base64Url.encode(result);
  }

  static Future<bool> verify(
      String password, String salt, String expectedHash) async {
    final actual = await hash(password, salt);
    if (actual.length != expectedHash.length) return false;
    var difference = 0;
    for (var i = 0; i < actual.length; i++) {
      difference |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return difference == 0;
  }
}
