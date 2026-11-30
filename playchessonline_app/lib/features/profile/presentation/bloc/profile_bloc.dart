import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../play/domain/entities/chess_game.dart';
import '../../domain/entities/profile_data.dart';
import '../../domain/repositories/i_profile_repository.dart';
import '../../domain/usecases/profile_usecases.dart';

// --- Events ---
sealed class ProfileEvent extends Equatable {
  const ProfileEvent();
  @override
  List<Object?> get props => [];
}

final class ProfileLoaded extends ProfileEvent {
  const ProfileLoaded({this.userId, this.category});
  final String? userId;
  final String? category;
}

final class ProfileCategoryChanged extends ProfileEvent {
  const ProfileCategoryChanged({this.userId, required this.category});
  final String? userId;
  final String category;
}

final class ProfileUpdated extends ProfileEvent {
  const ProfileUpdated({required this.avatar, required this.country, required this.bio});
  final String avatar;
  final String country;
  final String bio;
}

final class ProfileTwoFactorToggled extends ProfileEvent {
  const ProfileTwoFactorToggled(this.enabled);
  final bool enabled;
}

final class ProfilePasswordChanged extends ProfileEvent {
  const ProfilePasswordChanged({required this.currentPassword, required this.newPassword});
  final String currentPassword;
  final String newPassword;
}

final class ProfileNotificationsCleared extends ProfileEvent {
  const ProfileNotificationsCleared();
}

// --- State ---
class ProfileState extends Equatable {
  const ProfileState({
    this.loading = true,
    this.category = 'rapid',
    this.games = const [],
    this.leaderboard = const [],
    this.notifications = const [],
    this.unreadCount = 0,
    this.profileNeedsRefresh = false,
    this.toastMessage,
  });

  final bool loading;
  final String category;
  final List<GameRecordEntity> games;
  final List<AuthUser> leaderboard;
  final List<NotificationItemEntity> notifications;
  final int unreadCount;
  final bool profileNeedsRefresh;
  final String? toastMessage;

  ProfileState copyWith({
    bool? loading,
    String? category,
    List<GameRecordEntity>? games,
    List<AuthUser>? leaderboard,
    List<NotificationItemEntity>? notifications,
    int? unreadCount,
    bool? profileNeedsRefresh,
    String? toastMessage,
    bool clearToast = false,
  }) {
    return ProfileState(
      loading: loading ?? this.loading,
      category: category ?? this.category,
      games: games ?? this.games,
      leaderboard: leaderboard ?? this.leaderboard,
      notifications: notifications ?? this.notifications,
      unreadCount: unreadCount ?? this.unreadCount,
      profileNeedsRefresh: profileNeedsRefresh ?? false,
      toastMessage: clearToast ? null : (toastMessage ?? this.toastMessage),
    );
  }

  @override
  List<Object?> get props => [
        loading,
        category,
        games,
        leaderboard,
        notifications,
        unreadCount,
        profileNeedsRefresh,
        toastMessage,
      ];
}

// --- BLoC ---
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({required IProfileRepository repository})
      : _loadDashboard = LoadProfileDashboardUseCase(repository),
        _updateProfile = UpdateProfileUseCase(repository),
        _toggle2fa = ToggleTwoFactorUseCase(repository),
        _changePassword = ChangePasswordUseCase(repository),
        _markRead = MarkNotificationsReadUseCase(repository),
        super(const ProfileState()) {
    on<ProfileLoaded>(_onLoad);
    on<ProfileCategoryChanged>(_onCategory);
    on<ProfileUpdated>(_onUpdate);
    on<ProfileTwoFactorToggled>(_onToggle2fa);
    on<ProfilePasswordChanged>(_onChangePassword);
    on<ProfileNotificationsCleared>(_onClearNotifs);
  }

  final LoadProfileDashboardUseCase _loadDashboard;
  final UpdateProfileUseCase _updateProfile;
  final ToggleTwoFactorUseCase _toggle2fa;
  final ChangePasswordUseCase _changePassword;
  final MarkNotificationsReadUseCase _markRead;

  Future<void> _onLoad(ProfileLoaded event, Emitter<ProfileState> emit) async {
    final cat = event.category ?? state.category;
    emit(state.copyWith(loading: true, category: cat, clearToast: true));
    final res = await _loadDashboard(userId: event.userId, category: cat);
    switch (res) {
      case Success<ProfileDashboardData>(value: final data):
        emit(state.copyWith(
          loading: false,
          games: data.games,
          leaderboard: data.leaderboard,
          notifications: data.notifications,
          unreadCount: data.unreadCount,
        ));
      case Err<ProfileDashboardData>(failure: final f):
        emit(state.copyWith(loading: false, toastMessage: f.message));
    }
  }

  Future<void> _onCategory(ProfileCategoryChanged event, Emitter<ProfileState> emit) async {
    await _onLoad(ProfileLoaded(userId: event.userId, category: event.category), emit);
  }

  Future<void> _onUpdate(ProfileUpdated event, Emitter<ProfileState> emit) async {
    final res = await _updateProfile(avatar: event.avatar, country: event.country, bio: event.bio);
    switch (res) {
      case Success<void>():
        emit(state.copyWith(profileNeedsRefresh: true, toastMessage: 'Profile updated'));
      case Err<void>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onToggle2fa(ProfileTwoFactorToggled event, Emitter<ProfileState> emit) async {
    final res = await _toggle2fa(event.enabled);
    switch (res) {
      case Success<bool>(value: final enabled):
        emit(state.copyWith(
          profileNeedsRefresh: true,
          toastMessage: enabled ? 'Two-Factor Auth enabled' : 'Two-Factor Auth disabled',
        ));
      case Err<bool>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onChangePassword(ProfilePasswordChanged event, Emitter<ProfileState> emit) async {
    final res = await _changePassword(
      currentPassword: event.currentPassword,
      newPassword: event.newPassword,
    );
    switch (res) {
      case Success<void>():
        emit(state.copyWith(toastMessage: 'Password updated'));
      case Err<void>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onClearNotifs(ProfileNotificationsCleared event, Emitter<ProfileState> emit) async {
    await _markRead();
    emit(state.copyWith(unreadCount: 0));
  }
}

