import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/i_auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';

// --- Events ---
sealed class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

final class AuthRestoreRequested extends AuthEvent {
  const AuthRestoreRequested();
}

final class AuthLoginSubmitted extends AuthEvent {
  const AuthLoginSubmitted({required this.identifier, required this.password});
  final String identifier;
  final String password;
  @override
  List<Object?> get props => [identifier, password];
}

final class AuthRegisterSubmitted extends AuthEvent {
  const AuthRegisterSubmitted({
    required this.username,
    required this.email,
    required this.password,
  });
  final String username;
  final String email;
  final String password;
  @override
  List<Object?> get props => [username, email, password];
}

final class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

final class AuthGuestRequested extends AuthEvent {
  const AuthGuestRequested();
}

final class AuthProfileRefreshed extends AuthEvent {
  const AuthProfileRefreshed();
}

final class AuthUserUpdated extends AuthEvent {
  const AuthUserUpdated(this.user);
  final AuthUser user;
  @override
  List<Object?> get props => [user];
}

final class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

// --- State ---
enum AuthStatus { initial, loading, authenticated, unauthenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthUser? user;
  final String? errorMessage;

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;
  bool get isLoading => status == AuthStatus.loading;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, user, errorMessage];
}

// --- BLoC ---
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required IAuthRepository repository})
      : _repository = repository,
        _login = LoginUseCase(repository),
        _register = RegisterUseCase(repository),
        _googleSignIn = GoogleSignInUseCase(repository),
        _guest = ContinueAsGuestUseCase(repository),
        _restore = RestoreSessionUseCase(repository),
        _refresh = RefreshProfileUseCase(repository),
        _logout = LogoutUseCase(repository),
        super(const AuthState()) {
    on<AuthRestoreRequested>(_onRestore);
    on<AuthLoginSubmitted>(_onLogin);
    on<AuthRegisterSubmitted>(_onRegister);
    on<AuthGoogleSignInRequested>(_onGoogle);
    on<AuthGuestRequested>(_onGuest);
    on<AuthProfileRefreshed>(_onRefresh);
    on<AuthUserUpdated>(_onUserUpdated);
    on<AuthLogoutRequested>(_onLogout);
  }

  final IAuthRepository _repository;
  final LoginUseCase _login;
  final RegisterUseCase _register;
  final GoogleSignInUseCase _googleSignIn;
  final ContinueAsGuestUseCase _guest;
  final RestoreSessionUseCase _restore;
  final RefreshProfileUseCase _refresh;
  final LogoutUseCase _logout;

  IAuthRepository get repository => _repository;

  Future<void> _onRestore(AuthRestoreRequested event, Emitter<AuthState> emit) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    final result = await _restore();
    switch (result) {
      case Success<AuthUser?>(value: final user):
        if (user != null) {
          emit(state.copyWith(status: AuthStatus.authenticated, user: user));
        } else {
          emit(state.copyWith(status: AuthStatus.unauthenticated, clearUser: true));
        }
      case Err<AuthUser?>():
        emit(state.copyWith(status: AuthStatus.unauthenticated, clearUser: true));
    }
  }

  Future<void> _handleAuthResult(
    Future<Result<AuthUser>> Function() action,
    Emitter<AuthState> emit,
  ) async {
    emit(state.copyWith(status: AuthStatus.loading, clearError: true));
    final result = await action();
    switch (result) {
      case Success<AuthUser>(value: final user):
        emit(state.copyWith(status: AuthStatus.authenticated, user: user, clearError: true));
      case Err<AuthUser>(failure: final failure):
        emit(state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          errorMessage: failure.message,
        ));
    }
  }

  Future<void> _onLogin(AuthLoginSubmitted event, Emitter<AuthState> emit) =>
      _handleAuthResult(() => _login(identifier: event.identifier, password: event.password), emit);

  Future<void> _onRegister(AuthRegisterSubmitted event, Emitter<AuthState> emit) =>
      _handleAuthResult(
        () => _register(username: event.username, email: event.email, password: event.password),
        emit,
      );

  Future<void> _onGoogle(AuthGoogleSignInRequested event, Emitter<AuthState> emit) =>
      _handleAuthResult(_googleSignIn.call, emit);

  Future<void> _onGuest(AuthGuestRequested event, Emitter<AuthState> emit) =>
      _handleAuthResult(_guest.call, emit);

  Future<void> _onRefresh(AuthProfileRefreshed event, Emitter<AuthState> emit) async {
    final result = await _refresh();
    if (result case Success<AuthUser>(value: final user)) {
      emit(state.copyWith(user: user));
    }
  }

  void _onUserUpdated(AuthUserUpdated event, Emitter<AuthState> emit) {
    emit(state.copyWith(status: AuthStatus.authenticated, user: event.user));
  }

  Future<void> _onLogout(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _logout();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }
}

