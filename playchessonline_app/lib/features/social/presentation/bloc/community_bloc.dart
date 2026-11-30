import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/social_entities.dart';
import '../../domain/repositories/i_social_repository.dart';
import '../../domain/usecases/social_usecases.dart';

// --- Events ---
sealed class CommunityEvent extends Equatable {
  const CommunityEvent();
  @override
  List<Object?> get props => [];
}

final class CommunityLoadedRequested extends CommunityEvent {
  const CommunityLoadedRequested();
}

final class CommunityUsersSearched extends CommunityEvent {
  const CommunityUsersSearched(this.query);
  final String query;
}

final class CommunityFriendRequestSent extends CommunityEvent {
  const CommunityFriendRequestSent(this.receiverId);
  final String receiverId;
}

final class CommunityFriendAccepted extends CommunityEvent {
  const CommunityFriendAccepted(this.friendshipId);
  final String friendshipId;
}

final class CommunityConversationOpened extends CommunityEvent {
  const CommunityConversationOpened(this.peerId);
  final String peerId;
}

final class CommunityMessageSent extends CommunityEvent {
  const CommunityMessageSent(this.content);
  final String content;
}

final class CommunityClubJoined extends CommunityEvent {
  const CommunityClubJoined(this.clubId);
  final String clubId;
}

final class CommunityTournamentJoined extends CommunityEvent {
  const CommunityTournamentJoined(this.tournamentId);
  final String tournamentId;
}

final class CommunityTournamentDetailsRequested extends CommunityEvent {
  const CommunityTournamentDetailsRequested(this.tournamentId);
  final String tournamentId;
}

final class CommunityTournamentDetailsCleared extends CommunityEvent {
  const CommunityTournamentDetailsCleared();
}

// --- State ---
class CommunityState extends Equatable {
  const CommunityState({
    this.loading = true,
    this.clubs = const [],
    this.tournaments = const [],
    this.friendships = const [],
    this.searchResults = const [],
    this.selectedPeerId,
    this.messages = const [],
    this.selectedTournament,
    this.toastMessage,
  });

  final bool loading;
  final List<ClubEntity> clubs;
  final List<TournamentEntity> tournaments;
  final List<FriendshipEntity> friendships;
  final List<UserSearchItemEntity> searchResults;
  final String? selectedPeerId;
  final List<DirectMessageEntity> messages;
  final TournamentEntity? selectedTournament;
  final String? toastMessage;

  CommunityState copyWith({
    bool? loading,
    List<ClubEntity>? clubs,
    List<TournamentEntity>? tournaments,
    List<FriendshipEntity>? friendships,
    List<UserSearchItemEntity>? searchResults,
    String? selectedPeerId,
    List<DirectMessageEntity>? messages,
    TournamentEntity? selectedTournament,
    bool clearSelectedTournament = false,
    String? toastMessage,
    bool clearToast = false,
  }) {
    return CommunityState(
      loading: loading ?? this.loading,
      clubs: clubs ?? this.clubs,
      tournaments: tournaments ?? this.tournaments,
      friendships: friendships ?? this.friendships,
      searchResults: searchResults ?? this.searchResults,
      selectedPeerId: selectedPeerId ?? this.selectedPeerId,
      messages: messages ?? this.messages,
      selectedTournament: clearSelectedTournament ? null : (selectedTournament ?? this.selectedTournament),
      toastMessage: clearToast ? null : (toastMessage ?? this.toastMessage),
    );
  }

  @override
  List<Object?> get props => [
        loading,
        clubs,
        tournaments,
        friendships,
        searchResults,
        selectedPeerId,
        messages,
        selectedTournament,
        toastMessage,
      ];
}

// --- BLoC ---
class CommunityBloc extends Bloc<CommunityEvent, CommunityState> {
  CommunityBloc({required ISocialRepository repository})
      : _loadCommunity = LoadCommunityUseCase(repository),
        _searchUsers = SearchUsersUseCase(repository),
        _sendFriend = SendFriendRequestUseCase(repository),
        _acceptFriend = AcceptFriendRequestUseCase(repository),
        _getMessages = GetDirectMessagesUseCase(repository),
        _sendMessage = SendDirectMessageUseCase(repository),
        _joinClub = JoinClubUseCase(repository),
        _registerTour = RegisterTournamentUseCase(repository),
        _getTourDetails = GetTournamentDetailsUseCase(repository),
        super(const CommunityState()) {
    on<CommunityLoadedRequested>(_onLoad);
    on<CommunityUsersSearched>(_onSearch);
    on<CommunityFriendRequestSent>(_onSendFriend);
    on<CommunityFriendAccepted>(_onAcceptFriend);
    on<CommunityConversationOpened>(_onOpenConversation);
    on<CommunityMessageSent>(_onSendMessage);
    on<CommunityClubJoined>(_onJoinClub);
    on<CommunityTournamentJoined>(_onJoinTour);
    on<CommunityTournamentDetailsRequested>(_onTourDetails);
    on<CommunityTournamentDetailsCleared>((_, emit) => emit(state.copyWith(clearSelectedTournament: true)));
  }

  final LoadCommunityUseCase _loadCommunity;
  final SearchUsersUseCase _searchUsers;
  final SendFriendRequestUseCase _sendFriend;
  final AcceptFriendRequestUseCase _acceptFriend;
  final GetDirectMessagesUseCase _getMessages;
  final SendDirectMessageUseCase _sendMessage;
  final JoinClubUseCase _joinClub;
  final RegisterTournamentUseCase _registerTour;
  final GetTournamentDetailsUseCase _getTourDetails;

  Future<void> _onLoad(CommunityLoadedRequested event, Emitter<CommunityState> emit) async {
    emit(state.copyWith(loading: true, clearToast: true));
    final res = await _loadCommunity();
    switch (res) {
      case Success<CommunityOverviewData>(value: final data):
        emit(state.copyWith(
          loading: false,
          clubs: data.clubs,
          tournaments: data.tournaments,
          friendships: data.friendships,
        ));
      case Err<CommunityOverviewData>(failure: final f):
        emit(state.copyWith(loading: false, toastMessage: f.message));
    }
  }

  Future<void> _onSearch(CommunityUsersSearched event, Emitter<CommunityState> emit) async {
    if (event.query.trim().isEmpty) return;
    final res = await _searchUsers(event.query.trim());
    if (res case Success<List<UserSearchItemEntity>>(value: final list)) {
      emit(state.copyWith(searchResults: list));
    }
  }

  Future<void> _onSendFriend(CommunityFriendRequestSent event, Emitter<CommunityState> emit) async {
    final res = await _sendFriend(event.receiverId);
    switch (res) {
      case Success<void>():
        emit(state.copyWith(toastMessage: 'Friend request sent'));
        add(const CommunityLoadedRequested());
      case Err<void>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onAcceptFriend(CommunityFriendAccepted event, Emitter<CommunityState> emit) async {
    await _acceptFriend(event.friendshipId);
    add(const CommunityLoadedRequested());
  }

  Future<void> _onOpenConversation(CommunityConversationOpened event, Emitter<CommunityState> emit) async {
    emit(state.copyWith(selectedPeerId: event.peerId));
    final res = await _getMessages(event.peerId);
    if (res case Success<List<DirectMessageEntity>>(value: final msgs)) {
      emit(state.copyWith(messages: msgs));
    }
  }

  Future<void> _onSendMessage(CommunityMessageSent event, Emitter<CommunityState> emit) async {
    final peer = state.selectedPeerId;
    if (peer == null || event.content.trim().isEmpty) return;
    await _sendMessage(receiverId: peer, content: event.content.trim());
    add(CommunityConversationOpened(peer));
  }

  Future<void> _onJoinClub(CommunityClubJoined event, Emitter<CommunityState> emit) async {
    final res = await _joinClub(event.clubId);
    switch (res) {
      case Success<void>():
        emit(state.copyWith(toastMessage: 'Joined club'));
        add(const CommunityLoadedRequested());
      case Err<void>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onJoinTour(CommunityTournamentJoined event, Emitter<CommunityState> emit) async {
    final res = await _registerTour(event.tournamentId);
    switch (res) {
      case Success<void>():
        emit(state.copyWith(toastMessage: 'Registered for tournament'));
        add(const CommunityLoadedRequested());
      case Err<void>(failure: final f):
        emit(state.copyWith(toastMessage: f.message));
    }
  }

  Future<void> _onTourDetails(CommunityTournamentDetailsRequested event, Emitter<CommunityState> emit) async {
    final res = await _getTourDetails(event.tournamentId);
    if (res case Success<TournamentEntity>(value: final tour)) {
      emit(state.copyWith(selectedTournament: tour));
    }
  }
}

