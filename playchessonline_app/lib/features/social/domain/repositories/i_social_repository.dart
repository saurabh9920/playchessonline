import '../../../../core/error/failures.dart';
import '../entities/social_entities.dart';

abstract interface class ISocialRepository {
  Future<Result<CommunityOverviewData>> loadCommunity();
  Future<Result<List<UserSearchItemEntity>>> searchUsers(String query);
  Future<Result<void>> sendFriendRequest(String receiverId);
  Future<Result<void>> acceptFriendRequest(String friendshipId);
  Future<Result<List<DirectMessageEntity>>> getMessages(String peerId);
  Future<Result<void>> sendMessage({required String receiverId, required String content});
  Future<Result<void>> joinClub(String clubId);
  Future<Result<void>> registerTournament(String tournamentId);
  Future<Result<TournamentEntity>> getTournamentDetails(String tournamentId);
}

