import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/entities/social_entities.dart';
import '../../domain/repositories/i_social_repository.dart';

class SocialRepositoryImpl implements ISocialRepository {
  const SocialRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  TournamentEntity _tournamentFromJson(Map<String, dynamic> json, [List<dynamic>? rawStandings]) {
    final standings = (rawStandings ?? const []).map((s) {
      final m = s as Map<String, dynamic>;
      return TournamentStandingEntity(
        username: (m['username'] ?? '') as String,
        score: (m['score'] ?? 0) as num,
      );
    }).toList();

    return TournamentEntity(
      id: (json['id'] ?? '') as String,
      name: (json['name'] ?? 'Tournament') as String,
      description: (json['description'] ?? '') as String,
      format: (json['format'] ?? 'swiss') as String,
      timeControl: (json['timeControl'] ?? '5+0') as String,
      status: (json['status'] ?? 'upcoming') as String,
      maxPlayers: ((json['maxPlayers'] ?? 64) as num).toInt(),
      participantCount: (json['participants'] as List<dynamic>? ?? const []).length,
      currentRound: ((json['currentRound'] ?? 0) as num).toInt(),
      totalRounds: ((json['totalRounds'] ?? 5) as num).toInt(),
      standings: standings,
    );
  }

  @override
  Future<Result<CommunityOverviewData>> loadCommunity() async {
    try {
      final clubsRes = await _api.get('/api/social/clubs');
      final toursRes = await _api.get('/api/tournaments');
      final friendsRes = await _api.get('/api/social/friends').catchError((_) => <String, dynamic>{});

      final clubs = (clubsRes['clubs'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return ClubEntity(
          id: (m['id'] ?? '') as String,
          name: (m['name'] ?? '') as String,
          description: (m['description'] ?? '') as String,
          visibility: (m['visibility'] ?? 'public') as String,
          memberCount: (m['members'] as List<dynamic>? ?? const []).length,
        );
      }).toList();

      final tournaments = (toursRes['tournaments'] as List<dynamic>? ?? [])
          .map((e) => _tournamentFromJson(e as Map<String, dynamic>))
          .toList();

      final friendships = (friendsRes['friendships'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return FriendshipEntity(
          id: (m['id'] ?? '') as String,
          requesterId: (m['requester_id'] ?? m['requesterId'] ?? '').toString(),
          receiverId: (m['receiver_id'] ?? m['receiverId'] ?? '').toString(),
          status: (m['status'] ?? 'pending') as String,
        );
      }).toList();

      return Success(CommunityOverviewData(
        clubs: clubs,
        tournaments: tournaments,
        friendships: friendships,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<UserSearchItemEntity>>> searchUsers(String query) async {
    try {
      final res = await _api.get('/api/users/search?q=${Uri.encodeComponent(query)}');
      final list = (res['users'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return UserSearchItemEntity(
          id: (m['id'] ?? '').toString(),
          username: (m['username'] ?? '').toString(),
          avatar: (m['avatar'] ?? '♟️').toString(),
        );
      }).toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> sendFriendRequest(String receiverId) async {
    try {
      await _api.post('/api/social/friends/request', {'receiverId': receiverId});
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> acceptFriendRequest(String friendshipId) async {
    try {
      await _api.post('/api/social/friends/$friendshipId/accept');
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<DirectMessageEntity>>> getMessages(String peerId) async {
    try {
      final res = await _api.get('/api/social/messages/$peerId');
      final list = (res['messages'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return DirectMessageEntity(
          senderId: (m['sender_id'] ?? m['senderId'] ?? '').toString(),
          content: (m['content'] ?? '').toString(),
        );
      }).toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> sendMessage({required String receiverId, required String content}) async {
    try {
      await _api.post('/api/social/messages', {'receiverId': receiverId, 'content': content});
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> joinClub(String clubId) async {
    try {
      await _api.post('/api/social/clubs/$clubId/join');
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> registerTournament(String tournamentId) async {
    try {
      await _api.post('/api/tournaments/$tournamentId/register');
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<TournamentEntity>> getTournamentDetails(String tournamentId) async {
    try {
      final res = await _api.get('/api/tournaments/$tournamentId');
      return Success(_tournamentFromJson(
        res['tournament'] as Map<String, dynamic>,
        res['standings'] as List<dynamic>?,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

