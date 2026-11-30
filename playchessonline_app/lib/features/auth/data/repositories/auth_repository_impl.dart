import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../../core/network/socket_service.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/i_auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../datasources/firebase_google_auth_service.dart';
import '../models/auth_user_model.dart';

/// Data-layer implementation of [IAuthRepository].
class AuthRepositoryImpl implements IAuthRepository {
  AuthRepositoryImpl({
    required ApiService api,
    required this.socket,
    TokenStorage? storage,
    FirebaseGoogleAuthService? googleAuth,
    AuthRemoteDataSource? remote,
  })  : _api = api,
        _storage = storage ?? TokenStorage(),
        _googleAuth = googleAuth ?? FirebaseGoogleAuthService(),
        _remote = remote ?? AuthRemoteDataSource(api) {
    _api.onTokensRefreshed = (newToken, newRefresh) async {
      final existingRefresh = newRefresh ?? await _storage.readRefreshToken();
      await _storage.saveTokens(accessToken: newToken, refreshToken: existingRefresh);
    };
  }

  final ApiService _api;
  final SocketService socket;
  final TokenStorage _storage;
  final FirebaseGoogleAuthService _googleAuth;
  final AuthRemoteDataSource _remote;

  @override
  Future<Result<AuthUser?>> restoreSession() async {
    try {
      final token = await _storage.readAccessToken();
      final refresh = await _storage.readRefreshToken();
      if (token == null || token.isEmpty) return const Success(null);

      _api.setToken(token, refreshToken: refresh);
      final data = await _remote.fetchMe();
      final user = AuthUserModel.fromJson(data['user'] as Map<String, dynamic>);
      socket.connect(token: token, username: user.username);
      return Success(user);
    } catch (e) {
      await logout();
      return Err(AuthFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<AuthUser>> login({
    required String identifier,
    required String password,
  }) =>
      _authenticate(() => _remote.login(identifier, password));

  @override
  Future<Result<AuthUser>> register({
    required String username,
    required String email,
    required String password,
  }) =>
      _authenticate(() => _remote.register(username, email, password));

  @override
  Future<Result<AuthUser>> loginWithGoogleFirebase() async {
    try {
      final idToken = await _googleAuth.signInAndGetIdToken();
      return await _authenticate(() => _remote.googleLogin(idToken));
    } catch (e) {
      return Err(AuthFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<AuthUser>> continueAsGuest() =>
      _authenticate(_remote.guestLogin);

  Future<Result<AuthUser>> _authenticate(
    Future<Map<String, dynamic>> Function() fn,
  ) async {
    try {
      final data = await fn();
      final token = data['token'] as String;
      final refreshToken = data['refreshToken'] as String?;
      final user = AuthUserModel.fromJson(data['user'] as Map<String, dynamic>);
      _api.setToken(token, refreshToken: refreshToken);
      await _storage.saveTokens(accessToken: token, refreshToken: refreshToken);
      socket.connect(token: token, username: user.username);
      return Success(user);
    } catch (e) {
      return Err(AuthFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<AuthUser>> refreshProfile() async {
    try {
      final data = await _remote.fetchMe();
      return Success(AuthUserModel.fromJson(data['user'] as Map<String, dynamic>));
    } catch (e) {
      return Err(AuthFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<String?>> requestPasswordReset(String email) async {
    try {
      final res = await _remote.requestPasswordReset(email);
      return Success(res['resetToken'] as String?);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {
    try {
      await _remote.confirmPasswordReset(token, newPassword);
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<void> logout() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await _remote.logout(refreshToken);
      } catch (_) {}
    }
    await _googleAuth.signOut();
    _api.setToken(null);
    socket.disconnect();
    await _storage.clear();
  }
}
