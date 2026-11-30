import 'package:flutter_test/flutter_test.dart';
import 'package:playchessonline_app/core/error/failures.dart';
import 'package:playchessonline_app/features/auth/domain/entities/auth_user.dart';
import 'package:playchessonline_app/features/auth/domain/repositories/i_auth_repository.dart';
import 'package:playchessonline_app/features/auth/domain/usecases/auth_usecases.dart';
import 'package:playchessonline_app/features/auth/presentation/bloc/auth_bloc.dart';

class _FakeAuthRepo implements IAuthRepository {
  @override
  Future<Result<AuthUser>> continueAsGuest() async => const Success(_sampleUser);

  @override
  Future<Result<AuthUser>> login({
    required String identifier,
    required String password,
  }) async =>
      const Success(_sampleUser);

  @override
  Future<Result<AuthUser>> loginWithGoogleFirebase() async => const Success(_sampleUser);

  @override
  Future<void> logout() async {}

  @override
  Future<Result<AuthUser>> register({
    required String username,
    required String email,
    required String password,
  }) async =>
      const Success(_sampleUser);

  @override
  Future<Result<AuthUser?>> restoreSession() async => const Success(_sampleUser);

  @override
  Future<Result<AuthUser>> refreshProfile() async => const Success(_sampleUser);

  @override
  Future<Result<String?>> requestPasswordReset(String email) async => const Success('tok');

  @override
  Future<Result<void>> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async =>
      const Success(null);
}

const _sampleUser = AuthUser(
  id: 'u1',
  username: 'ChessMaster',
  email: 'cm@chess.dev',
  role: 'player',
  country: 'US',
  avatar: '♟️',
  rapidRating: 1200,
  blitzRating: 1200,
  bulletRating: 1200,
  puzzleRating: 1200,
);

void main() {
  final repo = _FakeAuthRepo();

  test('LoginUseCase rejects empty credentials', () async {
    final useCase = LoginUseCase(repo);
    final res = await useCase(identifier: '', password: '');
    expect(res, isA<Err<AuthUser>>());
  });

  test('LoginUseCase succeeds with valid credentials', () async {
    final useCase = LoginUseCase(repo);
    final res = await useCase(identifier: 'ChessMaster', password: 'secret');
    expect(res, isA<Success<AuthUser>>());
  });

  test('RegisterUseCase validates username and password length', () async {
    final useCase = RegisterUseCase(repo);
    final invalid = await useCase(username: 'ab', email: 'a@b.c', password: '123');
    expect(invalid, isA<Err<AuthUser>>());

    final valid = await useCase(username: 'magnus', email: 'm@b.c', password: 'password1');
    expect(valid, isA<Success<AuthUser>>());
  });

  test('GoogleSignInUseCase delegates to Firebase Google auth repository', () async {
    final useCase = GoogleSignInUseCase(repo);
    final res = await useCase();
    expect(res, isA<Success<AuthUser>>());
  });

  test('AuthBloc emits authenticated state on Google Sign-In and unauthenticated on logout', () async {
    final bloc = AuthBloc(repository: repo);
    bloc.add(const AuthGoogleSignInRequested());
    await expectLater(
      bloc.stream,
      emitsInOrder([
        const AuthState(status: AuthStatus.loading),
        const AuthState(status: AuthStatus.authenticated, user: _sampleUser),
      ]),
    );

    bloc.add(const AuthLogoutRequested());
    await expectLater(
      bloc.stream,
      emits(const AuthState(status: AuthStatus.unauthenticated)),
    );
    await bloc.close();
  });
}
