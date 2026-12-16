import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final accountPrivacyProvider = ChangeNotifierProvider<AccountPrivacy>(
  (ref) => AccountPrivacy(AccountPrivacy.saveCredential),
);

class AccountPrivacy extends ChangeNotifier {
  AccountPrivacy(this._saveCredential, [this._credential = '']);

  static const preferenceKey = 'account_privacy_pin_v1';
  final Future<void> Function(String) _saveCredential;

  static Future<void> saveCredential(String value) =>
      SharedPreferencesAsync().setString(preferenceKey, value);
  String _credential;
  bool _unlocked = false;
  int _lockGeneration = 0;
  int _failedAttempts = 0;
  DateTime? _retryAfter;

  bool get enabled => _credential.isNotEmpty;
  bool get locked => enabled && !_unlocked;

  void lock() {
    _lockGeneration++;
    if (!_unlocked) return;
    _unlocked = false;
    notifyListeners();
  }

  Future<String?> unlock(String pin) async {
    final generation = _lockGeneration;
    final error = await _verify(pin);
    if (error != null) return error;
    if (generation != _lockGeneration) return '账户已重新上锁，请重试';
    _unlocked = true;
    notifyListeners();
    return null;
  }

  Future<String?> setPin(String current, String replacement) async {
    if (enabled) {
      final error = await _verify(current);
      if (error != null) return error;
    }
    var credential = '';
    if (replacement.isNotEmpty) {
      final random = Random.secure();
      final salt = List.generate(16, (_) => random.nextInt(256));
      final digest = await compute(_derivePin, (replacement, salt));
      credential = '${base64Encode(salt)}:${base64Encode(digest)}';
    }
    await _saveCredential(credential);
    _credential = credential;
    _lockGeneration++;
    _unlocked = false;
    notifyListeners();
    return null;
  }

  Future<String?> _verify(String pin) async {
    final retryAfter = _retryAfter;
    if (retryAfter != null && DateTime.now().isBefore(retryAfter)) {
      return '尝试次数过多，请稍后再试';
    }
    final parts = _credential.split(':');
    if (parts.length != 2) return '无法读取账户密码设置';
    final List<int> salt;
    final List<int> expected;
    try {
      salt = base64Decode(parts[0]);
      expected = base64Decode(parts[1]);
    } on FormatException {
      return '无法读取账户密码设置';
    }
    final actual = await compute(_derivePin, (pin, salt));
    var difference = actual.length ^ expected.length;
    for (var i = 0; i < min(actual.length, expected.length); i++) {
      difference |= actual[i] ^ expected[i];
    }
    if (difference == 0) {
      _failedAttempts = 0;
      _retryAfter = null;
      return null;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _failedAttempts = 0;
      _retryAfter = DateTime.now().add(const Duration(seconds: 30));
      return '密码错误，请 30 秒后重试';
    }
    return '密码错误';
  }
}

List<int> _derivePin((String, List<int>) input) {
  final (pin, salt) = input;
  final hmac = Hmac(sha256, utf8.encode(pin));
  // PBKDF2-HMAC-SHA256，派生一个 32 字节块。
  var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final digest = Uint8List.fromList(block);
  for (var iteration = 1; iteration < 600000; iteration++) {
    block = hmac.convert(block).bytes;
    for (var index = 0; index < digest.length; index++) {
      digest[index] ^= block[index];
    }
  }
  return digest;
}
