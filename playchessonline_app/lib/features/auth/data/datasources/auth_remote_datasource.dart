import '../../../../core/network/api_service.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._api);
  final ApiService _api;

  Future<Map<String, dynamic>> login(String identifier, String password) =>
      _api.post('/api/auth/login', {'identifier': identifier, 'password': password});

  Future<Map<String, dynamic>> register(String username, String email, String password) =>
      _api.post('/api/auth/register', {'username': username, 'email': email, 'password': password});

  Future<Map<String, dynamic>> googleLogin(String idToken) =>
      _api.post('/api/auth/google', {'idToken': idToken});

  Future<Map<String, dynamic>> guestLogin() => _api.post('/api/auth/guest', {});

  Future<Map<String, dynamic>> fetchMe() => _api.get('/api/auth/me');

  Future<Map<String, dynamic>> requestPasswordReset(String email) =>
      _api.post('/api/auth/password-reset/request', {'email': email});

  Future<void> confirmPasswordReset(String token, String newPassword) =>
      _api.post('/api/auth/password-reset/confirm', {'token': token, 'newPassword': newPassword});

  Future<void> logout(String refreshToken) =>
      _api.post('/api/auth/logout', {'refreshToken': refreshToken});
}

