import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  ApiService({String? baseUrl})
      : baseUrl = baseUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'https://playchessonline-server.onrender.com',
            );

  final String baseUrl;
  String? _token;
  String? _refreshToken;
  Future<void> Function(String token, String? refreshToken)? onTokensRefreshed;

  void setToken(String? token, {String? refreshToken}) {
    _token = token;
    if (refreshToken != null) {
      _refreshToken = refreshToken;
    } else if (token == null) {
      _refreshToken = null;
    }
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null && _token!.isNotEmpty) 'Authorization': 'Bearer $_token',
      };

  Future<Map<String, dynamic>> get(String path) =>
      _send(() => http.get(Uri.parse('$baseUrl$path'), headers: _headers), path);

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) =>
      _send(
        () => http.post(
          Uri.parse('$baseUrl$path'),
          headers: _headers,
          body: jsonEncode(body ?? {}),
        ),
        path,
      );

  Future<Map<String, dynamic>> patch(String path, [Map<String, dynamic>? body]) =>
      _send(
        () => http.patch(
          Uri.parse('$baseUrl$path'),
          headers: _headers,
          body: jsonEncode(body ?? {}),
        ),
        path,
      );

  Future<Map<String, dynamic>> delete(String path) =>
      _send(() => http.delete(Uri.parse('$baseUrl$path'), headers: _headers), path);

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() requestFn,
    String path,
  ) async {
    var res = await requestFn();
    if (res.statusCode == 401 &&
        _refreshToken != null &&
        _refreshToken!.isNotEmpty &&
        !path.startsWith('/api/auth/')) {
      final refreshed = await _tryRefresh();
      if (refreshed) {
        res = await requestFn();
      }
    }
    return _decode(res);
  }

  Future<bool> _tryRefresh() async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': _refreshToken}),
      );
      if (res.statusCode >= 400) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final newToken = data['token'] as String?;
      final newRefresh = data['refreshToken'] as String?;
      if (newToken == null || newToken.isEmpty) return false;
      _token = newToken;
      if (newRefresh != null) _refreshToken = newRefresh;
      if (onTokensRefreshed != null) {
        await onTokensRefreshed!(newToken, newRefresh);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<String, dynamic> _decode(http.Response res) {
    final data = jsonDecode(res.body.isEmpty ? '{}' : res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw Exception(data['error'] ?? 'HTTP ${res.statusCode}');
    }
    return data;
  }
}
