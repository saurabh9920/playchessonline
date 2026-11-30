import '../../../../core/error/failures.dart';
import '../entities/auth_user.dart';
import '../repositories/i_auth_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser>> call({
    required String identifier,
    required String password,
  }) {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty || password.isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Credentials and password are required')),
      );
    }
    return _repository.login(identifier: trimmed, password: password);
  }
}

class RegisterUseCase {
  const RegisterUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser>> call({
    required String username,
    required String email,
    required String password,
  }) {
    if (username.trim().length < 3 || email.trim().isEmpty || password.length < 6) {
      return Future.value(
        const Err(ValidationFailure('Valid username, email, and 6+ char password required')),
      );
    }
    return _repository.register(
      username: username.trim(),
      email: email.trim().toLowerCase(),
      password: password,
    );
  }
}

class GoogleSignInUseCase {
  const GoogleSignInUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser>> call() => _repository.loginWithGoogleFirebase();
}

class ContinueAsGuestUseCase {
  const ContinueAsGuestUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser>> call() => _repository.continueAsGuest();
}

class RestoreSessionUseCase {
  const RestoreSessionUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser?>> call() => _repository.restoreSession();
}

class RefreshProfileUseCase {
  const RefreshProfileUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<AuthUser>> call() => _repository.refreshProfile();
}

class RequestPasswordResetUseCase {
  const RequestPasswordResetUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<String?>> call(String email) {
    if (email.trim().isEmpty) {
      return Future.value(const Err(ValidationFailure('Email is required')));
    }
    return _repository.requestPasswordReset(email.trim().toLowerCase());
  }
}

class ConfirmPasswordResetUseCase {
  const ConfirmPasswordResetUseCase(this._repository);
  final IAuthRepository _repository;

  Future<Result<void>> call({required String token, required String newPassword}) {
    if (token.trim().isEmpty || newPassword.length < 6) {
      return Future.value(const Err(ValidationFailure('Valid token and 6+ char password required')));
    }
    return _repository.confirmPasswordReset(token: token.trim(), newPassword: newPassword);
  }
}

class LogoutUseCase {
  const LogoutUseCase(this._repository);
  final IAuthRepository _repository;

  Future<void> call() => _repository.logout();
}
