import 'dart:async';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../../core/network/socket_service.dart';
import '../../domain/entities/chess_game.dart';
import '../../domain/repositories/i_play_repository.dart';
import '../models/play_models.dart';

class PlayRepositoryImpl implements IPlayRepository {
  PlayRepositoryImpl({required ApiService api, required SocketService socket})
      : _api = api,
        _socket = socket;

  final ApiService _api;
  final SocketService _socket;
  final _controller = StreamController<PlaySocketEvent>.broadcast();
  bool _bound = false;

  void _ensureBound() {
    if (_bound) return;
    _bound = true;

    _socket.on('queue_joined', (_) => _controller.add(const QueueJoinedSocketEvent()));
    _socket.on('queue_cancelled', (_) => _controller.add(const QueueCancelledSocketEvent()));
    _socket.on('challenge_created', (data) {
      _controller.add(ChallengeCreatedSocketEvent((data as Map)['code'] as String?));
    });
    _socket.on('match_found', (data) {
      final map = data as Map<String, dynamic>;
      final w = map['white'] as Map<String, dynamic>;
      final b = map['black'] as Map<String, dynamic>;
      _controller.add(MatchFoundSocketEvent(
        gameId: map['gameId'] as String,
        yourColor: map['yourColor'] as String,
        whiteName: w['username'] as String,
        whiteRating: ((w['rating'] ?? 1200) as num).toInt(),
        whiteTimeMs: ((w['timeMs'] ?? 600000) as num).toInt(),
        blackName: b['username'] as String,
        blackRating: ((b['rating'] ?? 1200) as num).toInt(),
        blackTimeMs: ((b['timeMs'] ?? 600000) as num).toInt(),
      ));
    });
    _socket.on('move_made', (data) {
      final map = data as Map<String, dynamic>;
      final mv = map['move'] as Map<String, dynamic>;
      _controller.add(MoveMadeSocketEvent(
        gameId: map['gameId'] as String,
        fen: map['fen'] as String,
        from: mv['from'] as String?,
        to: mv['to'] as String?,
        san: mv['san'] as String,
        whiteTimeMs: (map['whiteTimeMs'] as num?)?.toInt(),
        blackTimeMs: (map['blackTimeMs'] as num?)?.toInt(),
      ));
    });
    _socket.on('move_rejected', (data) {
      _controller.add(MoveRejectedSocketEvent((data as Map)['error']?.toString() ?? 'Move rejected'));
    });
    _socket.on('clock_sync', (data) {
      final map = data as Map<String, dynamic>;
      _controller.add(ClockSyncSocketEvent(
        gameId: map['gameId'] as String,
        whiteTimeMs: (map['whiteTimeMs'] as num?)?.toInt(),
        blackTimeMs: (map['blackTimeMs'] as num?)?.toInt(),
      ));
    });
    _socket.on('opponent_disconnected', (data) {
      _controller.add(OpponentDisconnectedSocketEvent((data as Map)['gameId'] as String));
    });
    _socket.on('draw_offered', (data) {
      final map = data as Map<String, dynamic>;
      _controller.add(DrawOfferedSocketEvent(
        gameId: map['gameId'] as String,
        byColor: map['by'] as String,
      ));
    });
    _socket.on('rematch_offered', (data) {
      final map = data as Map<String, dynamic>;
      _controller.add(RematchOfferedSocketEvent(
        gameId: map['gameId'] as String,
        byUserId: map['byUserId'] as String?,
      ));
    });
    _socket.on('chat_message', (data) {
      final map = data as Map<String, dynamic>;
      _controller.add(ChatMessageSocketEvent(
        gameId: map['gameId'] as String,
        sender: map['sender'] as String,
        message: map['message'] as String,
      ));
    });
    _socket.on('game_over', (data) {
      final map = data as Map<String, dynamic>;
      final opening = map['opening'] as Map<String, dynamic>?;
      _controller.add(GameOverSocketEvent(
        gameId: map['gameId'] as String,
        result: map['result'] as String,
        termination: map['termination'] as String,
        openingLabel: opening != null ? '${opening['eco']} ${opening['name']}' : null,
      ));
    });
  }

  @override
  Stream<PlaySocketEvent> watchSocketEvents() {
    _ensureBound();
    return _controller.stream;
  }

  @override
  Future<Result<List<BotEntity>>> getBots() async {
    try {
      final data = await _api.get('/api/games/bots');
      final list = (data['bots'] as List).map((e) => PlayModels.botFromJson(e as Map<String, dynamic>)).toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<BotMoveResponse?>> requestBotMove({required String fen, required String botId}) async {
    try {
      final res = await _api.post('/api/games/bot-move', {'fen': fen, 'botId': botId});
      final mv = res['move'] as Map<String, dynamic>?;
      if (mv == null) return const Success(null);
      return Success(BotMoveResponse(
        from: mv['from'] as String,
        to: mv['to'] as String,
        promotion: mv['promotion'] as String?,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> saveGame(Map<String, dynamic> payload) async {
    try {
      await _api.post('/api/games/save', payload);
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<GameRecordEntity>>> getGames({String? userId}) async {
    try {
      final query = userId != null ? '?userId=$userId' : '';
      final data = await _api.get('/api/games$query');
      final list = (data['games'] as List)
          .map((e) => PlayModels.gameFromJson(e as Map<String, dynamic>))
          .toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  void findMatch({required String timeControl, required bool rated, required String colorPreference}) {
    _ensureBound();
    _socket.emit('find_match', {
      'timeControl': timeControl,
      'rated': rated,
      'colorPreference': colorPreference,
    });
  }

  @override
  void cancelMatch() => _socket.emit('cancel_match');

  @override
  void createChallenge({required String timeControl, required bool rated, required String colorPreference}) {
    _ensureBound();
    _socket.emit('create_challenge', {
      'timeControl': timeControl,
      'rated': rated,
      'colorPreference': colorPreference,
    });
  }

  @override
  void joinChallenge(String code) {
    _ensureBound();
    _socket.emit('join_challenge', {'code': code});
  }

  @override
  void makeMove({
    required String gameId,
    required String from,
    required String to,
    required String promotion,
    required int expectedVersion,
  }) {
    _socket.emit('make_move', {
      'gameId': gameId,
      'from': from,
      'to': to,
      'promotion': promotion,
      'expectedVersion': expectedVersion,
    });
  }

  @override
  void offerDraw(String gameId) => _socket.emit('offer_draw', {'gameId': gameId});

  @override
  void respondDraw(String gameId, bool accept) =>
      _socket.emit('respond_draw', {'gameId': gameId, 'accept': accept});

  @override
  void claimDraw(String gameId) => _socket.emit('claim_draw', {'gameId': gameId});

  @override
  void resign(String gameId) => _socket.emit('resign', {'gameId': gameId});

  @override
  void requestRematch(String gameId) => _socket.emit('rematch_request', {'gameId': gameId});

  @override
  void acceptRematch(String gameId) => _socket.emit('rematch_accept', {'gameId': gameId});

  @override
  void sendChat(String gameId, String message) =>
      _socket.emit('send_chat', {'gameId': gameId, 'message': message});
}

