import 'package:equatable/equatable.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../play/domain/entities/chess_game.dart';

class NotificationItemEntity extends Equatable {
  const NotificationItemEntity({
    required this.id,
    required this.title,
    required this.type,
  });
  final String id;
  final String title;
  final String type;
  @override
  List<Object?> get props => [id, title, type];
}

class ProfileDashboardData extends Equatable {
  const ProfileDashboardData({
    this.games = const [],
    this.leaderboard = const [],
    this.notifications = const [],
    this.unreadCount = 0,
  });

  final List<GameRecordEntity> games;
  final List<AuthUser> leaderboard;
  final List<NotificationItemEntity> notifications;
  final int unreadCount;

  @override
  List<Object?> get props => [games, leaderboard, notifications, unreadCount];
}

