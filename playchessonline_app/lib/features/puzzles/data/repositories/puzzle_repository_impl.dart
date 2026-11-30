import 'dart:async';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../../core/network/socket_service.dart';
import '../../domain/entities/puzzle_entity.dart';
import '../../domain/repositories/i_puzzle_repository.dart';

class PuzzleRepositoryImpl implements IPuzzleRepository {
  PuzzleRepositoryImpl({required ApiService api, required SocketService socket})
      : _api = api,
        _socket = socket;

  final ApiService _api;
  final SocketService _socket;
  final _battleCtrl = StreamController<PuzzleBattleSocketEvent>.broadcast();
  bool _bound = false;

  PuzzleEntity _fromJson(Map<String, dynamic> json) => PuzzleEntity(
        id: json['id'] as String,
        title: (json['title'] ?? 'Puzzle') as String,
        theme: (json['theme'] ?? 'Tactics') as String,
        rating: ((json['rating'] ?? 1200) as num).toInt(),
        fen: json['fen'] as String,
        moves: List<String>.from(json['moves'] as List),
        description: (json['description'] ?? '') as String,
        isDaily: (json['isDaily'] ?? false) as bool,
      );

  void _ensureBound() {
    if (_bound) return;
    _bound = true;

    _socket.on('puzzle_battle:queued', (_) => _battleCtrl.add(const PuzzleBattleQueuedEvent()));
    _socket.on('puzzle_battle:cancelled', (_) => _battleCtrl.add(const PuzzleBattleCancelledEvent()));
    _socket.on('puzzle_battle:started', (data) {
      final map = data as Map<String, dynamic>;
      final list = (map['puzzles'] as List<dynamic>? ?? [])
          .map((e) => _fromJson({
                'title': 'Battle Puzzle',
                'description': 'Solve faster than your opponent!',
                'isDaily': false,
                ...(e as Map<String, dynamic>),
              }))
          .toList();
      _battleCtrl.add(PuzzleBattleStartedEvent(
        battleId: map['battleId'] as String,
        puzzles: list,
        players: (map['players'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>(),
      ));
    });
    _socket.on('puzzle_battle:score', (data) {
      final map = data as Map<String, dynamic>;
      _battleCtrl.add(PuzzleBattleScoreEvent(
        battleId: map['battleId'] as String,
        players: (map['players'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>(),
      ));
    });
    _socket.on('puzzle_battle:finished', (data) {
      final map = data as Map<String, dynamic>;
      _battleCtrl.add(PuzzleBattleFinishedEvent(
        battleId: map['battleId'] as String,
        winnerId: map['winnerId'] as String?,
      ));
    });
  }

  @override
  Stream<PuzzleBattleSocketEvent> watchBattleEvents() {
    _ensureBound();
    return _battleCtrl.stream;
  }

  @override
  Future<Result<PuzzleEntity>> getDailyPuzzle() async {
    try {
      final data = await _api.get('/api/puzzles/daily');
      return Success(_fromJson(data['puzzle'] as Map<String, dynamic>));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<PuzzleThemeEntity>>> getThemes() async {
    try {
      final data = await _api.get('/api/puzzles/themes');
      final list = (data['themes'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return PuzzleThemeEntity(
          theme: m['theme'] as String,
          count: ((m['count'] ?? 0) as num).toInt(),
        );
      }).toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<PuzzleEntity>> getNextPuzzle({
    required int rating,
    String? excludeId,
    String? theme,
  }) async {
    try {
      final params = <String>['rating=$rating'];
      if (excludeId != null) params.add('excludeId=$excludeId');
      if (theme != null && theme.isNotEmpty) params.add('theme=${Uri.encodeComponent(theme)}');
      final data = await _api.get('/api/puzzles/next?${params.join('&')}');
      return Success(_fromJson(data['puzzle'] as Map<String, dynamic>));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> submitAttempt({
    required String puzzleId,
    required bool solved,
    int timeTakenMs = 0,
    List<String> submittedMoves = const [],
  }) async {
    try {
      await _api.post('/api/puzzles/$puzzleId/attempt', {
        'solved': solved,
        'timeTakenMs': timeTakenMs,
        'submittedMoves': submittedMoves,
      });
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<PuzzleHistoryEntity>> getHistory() async {
    try {
      final data = await _api.get('/api/puzzles/history');
      final summary = (data['summary'] as Map<String, dynamic>?) ?? const {};
      final attempts = (data['attempts'] as List<dynamic>? ?? []).map((a) {
        final row = a as Map<String, dynamic>;
        return PuzzleAttemptRecordEntity(
          title: (row['title'] ?? row['puzzle_id'] ?? 'Puzzle').toString(),
          theme: (row['theme'] ?? '').toString(),
          puzzleRating: (row['puzzle_rating'] ?? '').toString(),
          isCorrect: row['is_correct'] == true || row['isCorrect'] == true,
        );
      }).toList();
      return Success(PuzzleHistoryEntity(
        total: ((summary['total'] ?? 0) as num).toInt(),
        solved: ((summary['solved'] ?? 0) as num).toInt(),
        accuracy: (summary['accuracy'] ?? 0) as num,
        attempts: attempts,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<PuzzleEntity>>> startRush({String mode = '3min'}) async {
    try {
      final res = await _api.post('/api/puzzles/rush/start', {'mode': mode});
      final raw = (res['puzzles'] as List<dynamic>? ?? []);
      return Success(raw.map((e) => _fromJson(e as Map<String, dynamic>)).toList());
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> finishRush({
    required String mode,
    required int score,
    required int mistakes,
    required int durationSeconds,
  }) async {
    try {
      await _api.post('/api/puzzles/rush/finish', {
        'mode': mode,
        'score': score,
        'mistakes': mistakes,
        'durationSeconds': durationSeconds,
      });
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  void findBattle() {
    _ensureBound();
    _socket.emit('puzzle_battle:find');
  }

  @override
  void cancelBattle() => _socket.emit('puzzle_battle:cancel');

  @override
  void submitBattleResult({required String battleId, required bool correct}) =>
      _socket.emit('puzzle_battle:solve', {'battleId': battleId, 'correct': correct});
}

