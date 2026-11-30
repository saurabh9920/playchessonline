import '../../../../core/error/failures.dart';
import '../entities/auth_user.dart';

/// Domain repository contract for authentication and session management.
abstract interface class IAuthRepository {
  Future<Result<AuthUser?>> restoreSession();
  Future<Result<AuthUser>> login({
    required String identifier,
    required String password,
  });
  Future<Result<AuthUser>> register({
    required String username,
    required String email,
    required String password,
  });
  Future<Result<AuthUser>> loginWithGoogleFirebase();
  Future<Result<AuthUser>> continueAsGuest();
  Future<Result<AuthUser>> refreshProfile();
  Future<Result<String?>> requestPasswordReset(String email);
  Future<Result<void>> confirmPasswordReset({
    required String token,
    required String newPassword,
  });
  Future<void> logout();
}
