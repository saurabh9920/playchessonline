import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores JWT access & refresh tokens securely via Keychain/Keystore,
/// falling back to SharedPreferences if secure storage is unavailable (e.g., tests).
class TokenStorage {
  TokenStorage({FlutterSecureStorage? secureStorage})
      : _secure = secureStorage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _secure;

  static const _accessKey = 'auth_token';
  static const _refreshKey = 'refresh_token';

  Future<void> saveTokens({required String accessToken, String? refreshToken}) async {
    try {
      await _secure.write(key: _accessKey, value: accessToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _secure.write(key: _refreshKey, value: refreshToken);
      }
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, accessToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await prefs.setString(_refreshKey, refreshToken);
      }
    }
  }

  Future<String?> readAccessToken() async {
    try {
      final val = await _secure.read(key: _accessKey);
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_accessKey);
  }

  Future<String?> readRefreshToken() async {
    try {
      final val = await _secure.read(key: _refreshKey);
      if (val != null && val.isNotEmpty) return val;
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_refreshKey);
  }

  Future<void> clear() async {
    try {
      await _secure.delete(key: _accessKey);
      await _secure.delete(key: _refreshKey);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
  }
}

