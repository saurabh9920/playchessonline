import '../../../../core/error/failures.dart';
import '../entities/social_entities.dart';
import '../repositories/i_social_repository.dart';

class LoadCommunityUseCase {
  const LoadCommunityUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<CommunityOverviewData>> call() => _repository.loadCommunity();
}

class SearchUsersUseCase {
  const SearchUsersUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<List<UserSearchItemEntity>>> call(String query) => _repository.searchUsers(query);
}

class SendFriendRequestUseCase {
  const SendFriendRequestUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<void>> call(String receiverId) => _repository.sendFriendRequest(receiverId);
}

class AcceptFriendRequestUseCase {
  const AcceptFriendRequestUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<void>> call(String friendshipId) => _repository.acceptFriendRequest(friendshipId);
}

class GetDirectMessagesUseCase {
  const GetDirectMessagesUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<List<DirectMessageEntity>>> call(String peerId) => _repository.getMessages(peerId);
}

class SendDirectMessageUseCase {
  const SendDirectMessageUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<void>> call({required String receiverId, required String content}) =>
      _repository.sendMessage(receiverId: receiverId, content: content);
}

class JoinClubUseCase {
  const JoinClubUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<void>> call(String clubId) => _repository.joinClub(clubId);
}

class RegisterTournamentUseCase {
  const RegisterTournamentUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<void>> call(String tournamentId) => _repository.registerTournament(tournamentId);
}

class GetTournamentDetailsUseCase {
  const GetTournamentDetailsUseCase(this._repository);
  final ISocialRepository _repository;
  Future<Result<TournamentEntity>> call(String tournamentId) =>
      _repository.getTournamentDetails(tournamentId);
}

