import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../auth/data/models/auth_user_model.dart';
import '../../../play/data/models/play_models.dart';
import '../../domain/entities/profile_data.dart';
import '../../domain/repositories/i_profile_repository.dart';

class ProfileRepositoryImpl implements IProfileRepository {
  const ProfileRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<ProfileDashboardData>> loadProfileDashboard({
    String? userId,
    required String category,
  }) async {
    try {
      final gamesQuery = userId != null ? '?userId=$userId' : '';
      final gamesFuture = _api.get('/api/games$gamesQuery');
      final boardFuture = _api.get('/api/users/leaderboard?category=$category');
      final notifFuture = _api.get('/api/notifications').catchError((_) => <String, dynamic>{});

      final results = await Future.wait([gamesFuture, boardFuture, notifFuture]);

      final games = (results[0]['games'] as List<dynamic>? ?? [])
          .map((e) => PlayModels.gameFromJson(e as Map<String, dynamic>))
          .toList();
      final players = (results[1]['players'] as List<dynamic>? ?? [])
          .map((e) => AuthUserModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final notifs = (results[2]['notifications'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return NotificationItemEntity(
          id: (m['id'] ?? '').toString(),
          title: (m['title'] ?? 'Notification').toString(),
          type: (m['notification_type'] ?? m['notificationType'] ?? '').toString(),
        );
      }).toList();
      final unread = ((results[2]['unreadCount'] ?? 0) as num).toInt();

      return Success(ProfileDashboardData(
        games: games,
        leaderboard: players,
        notifications: notifs,
        unreadCount: unread,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> updateProfile({
    required String avatar,
    required String country,
    required String bio,
  }) async {
    try {
      await _api.patch('/api/users/me', {
        'avatar': avatar,
        'country': country,
        'bio': bio,
      });
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<bool>> toggleTwoFactor(bool enabled) async {
    try {
      final res = await _api.post('/api/users/me/2fa/toggle', {'enabled': enabled});
      return Success(res['twoFactorEnabled'] == true);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _api.post('/api/users/me/change-password', {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> markAllNotificationsRead() async {
    try {
      await _api.post('/api/notifications/read-all');
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

