import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureSessionStorage {
  final FlutterSecureStorage _storage;
  SecureSessionStorage(this._storage);

  static const _timeout = Duration(seconds: 4);
  static const _tokenKey = 'auth_token';
  static const _mpinKey = 'user_mpin';
  static const _loggedOutKey = 'logged_out';

  Future<String?> _safeRead(String key) async {
    try {
      return await _storage.read(key: key).timeout(_timeout);
    } catch (e) {
      debugPrint('[SecureSessionStorage] Failed reading "$key": $e');
      // On Android Keystore corruption/backup mismatch, clearing unreadable
      // encrypted entries lets the app recover to login on subsequent launches.
      await clearAll();
      return null;
    }
  }

  Future<void> _safeWrite(String key, String value) async {
    try {
      await _storage.write(key: key, value: value).timeout(_timeout);
    } catch (e) {
      debugPrint('[SecureSessionStorage] Failed writing "$key": $e');
    }
  }

  Future<void> saveToken(String token) => _safeWrite(_tokenKey, token);
  Future<String?> readToken() => _safeRead(_tokenKey);

  Future<void> saveMpin(String mpin) => _safeWrite(_mpinKey, mpin);
  Future<String?> readMpin() => _safeRead(_mpinKey);

  Future<void> markLoggedIn() => _safeWrite(_loggedOutKey, 'false');

  Future<void> markLoggedOut() => _safeWrite(_loggedOutKey, 'true');

  Future<bool> isLoggedOut() async {
    final value = await _safeRead(_loggedOutKey);
    return value != 'false';
  }

  Future<void> clearAll() async {
    try {
      await _storage.deleteAll().timeout(_timeout);
    } catch (e) {
      debugPrint('[SecureSessionStorage] Failed clearing storage: $e');
    }
  }
}

final secureSessionStorageProvider = Provider<SecureSessionStorage>((ref) {
  return SecureSessionStorage(
    const FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: true),
    ),
  );
});
