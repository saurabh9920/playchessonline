import 'package:equatable/equatable.dart';

class ClubEntity extends Equatable {
  const ClubEntity({
    required this.id,
    required this.name,
    required this.description,
    required this.visibility,
    required this.memberCount,
  });

  final String id;
  final String name;
  final String description;
  final String visibility;
  final int memberCount;

  @override
  List<Object?> get props => [id, name, description, visibility, memberCount];
}

class TournamentStandingEntity extends Equatable {
  const TournamentStandingEntity({required this.username, required this.score});
  final String username;
  final num score;
  @override
  List<Object?> get props => [username, score];
}

class TournamentEntity extends Equatable {
  const TournamentEntity({
    required this.id,
    required this.name,
    required this.description,
    required this.format,
    required this.timeControl,
    required this.status,
    required this.maxPlayers,
    required this.participantCount,
    this.currentRound = 0,
    this.totalRounds = 5,
    this.standings = const [],
  });

  final String id;
  final String name;
  final String description;
  final String format;
  final String timeControl;
  final String status;
  final int maxPlayers;
  final int participantCount;
  final int currentRound;
  final int totalRounds;
  final List<TournamentStandingEntity> standings;

  @override
  List<Object?> get props => [id, name, format, timeControl, status, participantCount];
}

class FriendshipEntity extends Equatable {
  const FriendshipEntity({
    required this.id,
    required this.requesterId,
    required this.receiverId,
    required this.status,
  });

  final String id;
  final String requesterId;
  final String receiverId;
  final String status;

  @override
  List<Object?> get props => [id, requesterId, receiverId, status];
}

class DirectMessageEntity extends Equatable {
  const DirectMessageEntity({required this.senderId, required this.content});
  final String senderId;
  final String content;
  @override
  List<Object?> get props => [senderId, content];
}

class UserSearchItemEntity extends Equatable {
  const UserSearchItemEntity({
    required this.id,
    required this.username,
    required this.avatar,
  });
  final String id;
  final String username;
  final String avatar;
  @override
  List<Object?> get props => [id, username, avatar];
}

class CommunityOverviewData extends Equatable {
  const CommunityOverviewData({
    this.clubs = const [],
    this.tournaments = const [],
    this.friendships = const [],
  });

  final List<ClubEntity> clubs;
  final List<TournamentEntity> tournaments;
  final List<FriendshipEntity> friendships;

  @override
  List<Object?> get props => [clubs, tournaments, friendships];
}
