import 'dart:async';
import 'package:chess/chess.dart' as ch;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../domain/entities/puzzle_entity.dart';
import '../../domain/repositories/i_puzzle_repository.dart';
import '../../domain/usecases/puzzle_usecases.dart';

enum PuzzleMode { standard, rush, battle, history }

// --- Events ---
sealed class PuzzlesEvent extends Equatable {
  const PuzzlesEvent();
  @override
  List<Object?> get props => [];
}

final class PuzzlesInitialized extends PuzzlesEvent {
  const PuzzlesInitialized({this.currentUserId, this.puzzleRating = 1200});
  final String? currentUserId;
  final int puzzleRating;
}

final class PuzzleDailyRequested extends PuzzlesEvent {
  const PuzzleDailyRequested();
}

final class PuzzleNextRequested extends PuzzlesEvent {
  const PuzzleNextRequested({this.rating = 1200});
  final int rating;
}

final class PuzzleThemeSelected extends PuzzlesEvent {
  const PuzzleThemeSelected({required this.theme, this.rating = 1200});
  final String? theme;
  final int rating;
}

final class PuzzleRetried extends PuzzlesEvent {
  const PuzzleRetried();
}

final class PuzzleHintRequested extends PuzzlesEvent {
  const PuzzleHintRequested();
}

final class PuzzleMovePlayed extends PuzzlesEvent {
  const PuzzleMovePlayed(this.move);
  final ChessMoveInput move;
}

final class PuzzleRushStarted extends PuzzlesEvent {
  const PuzzleRushStarted({this.rushMode = '3min'});
  final String rushMode;
}

final class _PuzzleRushTicked extends PuzzlesEvent {
  const _PuzzleRushTicked();
}

final class PuzzleBattleToggled extends PuzzlesEvent {
  const PuzzleBattleToggled();
}

final class PuzzleHistoryRequested extends PuzzlesEvent {
  const PuzzleHistoryRequested();
}

final class _PuzzleBattleSocketReceived extends PuzzlesEvent {
  const _PuzzleBattleSocketReceived(this.event);
  final PuzzleBattleSocketEvent event;
}

// --- State ---
class PuzzlesState extends Equatable {
  const PuzzlesState({
    this.mode = PuzzleMode.standard,
    this.puzzle,
    this.boardFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    this.moveIndex = 0,
    this.streak = 0,
    this.status = 'Find the best move!',
    this.solved = false,
    this.failed = false,
    this.loading = true,
    this.lastFrom,
    this.lastTo,
    this.themes = const [],
    this.selectedTheme,
    this.rushScore = 0,
    this.rushMistakes = 0,
    this.rushSecondsLeft = 180,
    this.battleSearching = false,
    this.battleId,
    this.battlePlayers = const [],
    this.battleResult,
    this.history,
    this.profileNeedsRefresh = false,
  });

  final PuzzleMode mode;
  final PuzzleEntity? puzzle;
  final String boardFen;
  final int moveIndex;
  final int streak;
  final String status;
  final bool solved;
  final bool failed;
  final bool loading;
  final String? lastFrom;
  final String? lastTo;
  final List<PuzzleThemeEntity> themes;
  final String? selectedTheme;
  final int rushScore;
  final int rushMistakes;
  final int rushSecondsLeft;
  final bool battleSearching;
  final String? battleId;
  final List<Map<String, dynamic>> battlePlayers;
  final String? battleResult;
  final PuzzleHistoryEntity? history;
  final bool profileNeedsRefresh;

  PuzzlesState copyWith({
    PuzzleMode? mode,
    PuzzleEntity? puzzle,
    String? boardFen,
    int? moveIndex,
    int? streak,
    String? status,
    bool? solved,
    bool? failed,
    bool? loading,
    String? lastFrom,
    bool clearLastFrom = false,
    String? lastTo,
    bool clearLastTo = false,
    List<PuzzleThemeEntity>? themes,
    String? selectedTheme,
    bool clearSelectedTheme = false,
    int? rushScore,
    int? rushMistakes,
    int? rushSecondsLeft,
    bool? battleSearching,
    String? battleId,
    List<Map<String, dynamic>>? battlePlayers,
    String? battleResult,
    bool clearBattleResult = false,
    PuzzleHistoryEntity? history,
    bool? profileNeedsRefresh,
  }) {
    return PuzzlesState(
      mode: mode ?? this.mode,
      puzzle: puzzle ?? this.puzzle,
      boardFen: boardFen ?? this.boardFen,
      moveIndex: moveIndex ?? this.moveIndex,
      streak: streak ?? this.streak,
      status: status ?? this.status,
      solved: solved ?? this.solved,
      failed: failed ?? this.failed,
      loading: loading ?? this.loading,
      lastFrom: clearLastFrom ? null : (lastFrom ?? this.lastFrom),
      lastTo: clearLastTo ? null : (lastTo ?? this.lastTo),
      themes: themes ?? this.themes,
      selectedTheme: clearSelectedTheme ? null : (selectedTheme ?? this.selectedTheme),
      rushScore: rushScore ?? this.rushScore,
      rushMistakes: rushMistakes ?? this.rushMistakes,
      rushSecondsLeft: rushSecondsLeft ?? this.rushSecondsLeft,
      battleSearching: battleSearching ?? this.battleSearching,
      battleId: battleId ?? this.battleId,
      battlePlayers: battlePlayers ?? this.battlePlayers,
      battleResult: clearBattleResult ? null : (battleResult ?? this.battleResult),
      history: history ?? this.history,
      profileNeedsRefresh: profileNeedsRefresh ?? false,
    );
  }

  @override
  List<Object?> get props => [
        mode,
        puzzle,
        boardFen,
        moveIndex,
        streak,
        status,
        solved,
        failed,
        loading,
        lastFrom,
        lastTo,
        themes,
        selectedTheme,
        rushScore,
        rushMistakes,
        rushSecondsLeft,
        battleSearching,
        battleId,
        battlePlayers,
        battleResult,
        history,
        profileNeedsRefresh,
      ];
}

// --- BLoC ---
class PuzzlesBloc extends Bloc<PuzzlesEvent, PuzzlesState> {
  PuzzlesBloc({required IPuzzleRepository repository})
      : _repository = repository,
        _getDaily = GetDailyPuzzleUseCase(repository),
        _getThemes = GetPuzzleThemesUseCase(repository),
        _getNext = GetNextPuzzleUseCase(repository),
        _submitAttempt = SubmitPuzzleAttemptUseCase(repository),
        _getHistory = GetPuzzleHistoryUseCase(repository),
        _startRush = StartPuzzleRushUseCase(repository),
        _finishRush = FinishPuzzleRushUseCase(repository),
        super(const PuzzlesState()) {
    on<PuzzlesInitialized>(_onInit);
    on<PuzzleDailyRequested>(_onLoadDaily);
    on<PuzzleNextRequested>(_onLoadNext);
    on<PuzzleThemeSelected>(_onThemeSelected);
    on<PuzzleRetried>(_onRetry);
    on<PuzzleHintRequested>(_onHint);
    on<PuzzleMovePlayed>(_onMove);
    on<PuzzleRushStarted>(_onStartRush);
    on<_PuzzleRushTicked>(_onRushTick);
    on<PuzzleBattleToggled>(_onToggleBattle);
    on<PuzzleHistoryRequested>(_onLoadHistory);
    on<_PuzzleBattleSocketReceived>(_onBattleSocket);
  }

  final IPuzzleRepository _repository;
  final GetDailyPuzzleUseCase _getDaily;
  final GetPuzzleThemesUseCase _getThemes;
  final GetNextPuzzleUseCase _getNext;
  final SubmitPuzzleAttemptUseCase _submitAttempt;
  final GetPuzzleHistoryUseCase _getHistory;
  final StartPuzzleRushUseCase _startRush;
  final FinishPuzzleRushUseCase _finishRush;

  ch.Chess _game = ch.Chess();
  DateTime _puzzleStartedAt = DateTime.now();
  List<PuzzleEntity> _rushQueue = [];
  String _rushMode = '3min';
  Timer? _rushTimer;
  StreamSubscription<PuzzleBattleSocketEvent>? _battleSub;
  String? _currentUserId;

  Future<void> _onInit(PuzzlesInitialized event, Emitter<PuzzlesState> emit) async {
    _currentUserId = event.currentUserId;
    _battleSub ??= _repository.watchBattleEvents().listen((e) => add(_PuzzleBattleSocketReceived(e)));
    final themesRes = await _getThemes();
    if (themesRes case Success<List<PuzzleThemeEntity>>(value: final themes)) {
      emit(state.copyWith(themes: themes));
    }
    await _onLoadDaily(const PuzzleDailyRequested(), emit);
  }

  void _applyPuzzle(PuzzleEntity puzzle, Emitter<PuzzlesState> emit, {PuzzleMode? mode}) {
    _game = ch.Chess.fromFEN(puzzle.fen);
    _puzzleStartedAt = DateTime.now();
    emit(state.copyWith(
      mode: mode ?? state.mode,
      puzzle: puzzle,
      boardFen: _game.fen,
      moveIndex: 0,
      solved: false,
      failed: false,
      clearLastFrom: true,
      clearLastTo: true,
      status: '${puzzle.theme} • Rating ${puzzle.rating}',
      loading: false,
    ));
  }

  Future<void> _onLoadDaily(PuzzleDailyRequested event, Emitter<PuzzlesState> emit) async {
    _rushTimer?.cancel();
    emit(state.copyWith(mode: PuzzleMode.standard, loading: true));
    final res = await _getDaily();
    switch (res) {
      case Success<PuzzleEntity>(value: final puzzle):
        _applyPuzzle(puzzle, emit, mode: PuzzleMode.standard);
      case Err<PuzzleEntity>(failure: final f):
        emit(state.copyWith(loading: false, status: f.message));
    }
  }

  Future<void> _onLoadNext(PuzzleNextRequested event, Emitter<PuzzlesState> emit) async {
    emit(state.copyWith(loading: true));
    final res = await _getNext(
      rating: event.rating,
      excludeId: state.puzzle?.id,
      theme: state.selectedTheme,
    );
    switch (res) {
      case Success<PuzzleEntity>(value: final puzzle):
        _applyPuzzle(puzzle, emit);
      case Err<PuzzleEntity>(failure: final f):
        emit(state.copyWith(loading: false, status: f.message));
    }
  }

  Future<void> _onThemeSelected(PuzzleThemeSelected event, Emitter<PuzzlesState> emit) async {
    emit(state.copyWith(
      selectedTheme: event.theme,
      clearSelectedTheme: event.theme == null,
    ));
    await _onLoadNext(PuzzleNextRequested(rating: event.rating), emit);
  }

  void _onRetry(PuzzleRetried event, Emitter<PuzzlesState> emit) {
    if (state.puzzle != null) _applyPuzzle(state.puzzle!, emit);
  }

  void _onHint(PuzzleHintRequested event, Emitter<PuzzlesState> emit) {
    final p = state.puzzle;
    if (p == null || state.moveIndex >= p.moves.length) return;
    final uci = p.moves[state.moveIndex];
    emit(state.copyWith(status: 'Hint: Move piece from ${uci.substring(0, 2)} to ${uci.substring(2, 4)}'));
  }

  Future<void> _onMove(PuzzleMovePlayed event, Emitter<PuzzlesState> emit) async {
    final p = state.puzzle;
    if (p == null || state.solved || state.failed) return;

    final expectedUci = p.moves[state.moveIndex];
    final input = event.move;
    final playedUci = '${input.from}${input.to}${input.promotion ?? ''}';

    final moved = _game.move({
      'from': input.from,
      'to': input.to,
      if (input.promotion != null) 'promotion': input.promotion,
    });
    if (!moved) return;

    if (playedUci == expectedUci || '${input.from}${input.to}' == expectedUci) {
      final nextIndex = state.moveIndex + 1;
      emit(state.copyWith(
        boardFen: _game.fen,
        lastFrom: input.from,
        lastTo: input.to,
        moveIndex: nextIndex,
      ));

      if (nextIndex >= p.moves.length) {
        if (state.mode == PuzzleMode.rush) {
          final nextScore = state.rushScore + 1;
          emit(state.copyWith(rushScore: nextScore));
          if (nextScore < _rushQueue.length) {
            _applyPuzzle(_rushQueue[nextScore], emit);
          } else {
            await _finishRushSession(emit);
          }
          return;
        }
        if (state.mode == PuzzleMode.battle && state.battleId != null) {
          _repository.submitBattleResult(battleId: state.battleId!, correct: true);
          final nextIdx = (_rushQueue.indexOf(p) + 1) % _rushQueue.length;
          _applyPuzzle(_rushQueue[nextIdx], emit);
          return;
        }

        final elapsed = DateTime.now().difference(_puzzleStartedAt).inMilliseconds;
        emit(state.copyWith(
          solved: true,
          streak: state.streak + 1,
          status: 'Correct! Puzzle solved!',
          profileNeedsRefresh: true,
        ));
        await _submitAttempt(
          puzzleId: p.id,
          solved: true,
          timeTakenMs: elapsed,
          submittedMoves: p.moves,
        );
      } else {
        final reply = p.moves[nextIndex];
        await Future.delayed(const Duration(milliseconds: 280));
        _game.move({
          'from': reply.substring(0, 2),
          'to': reply.substring(2, 4),
          if (reply.length > 4) 'promotion': reply.substring(4, 5),
        });
        emit(state.copyWith(
          boardFen: _game.fen,
          lastFrom: reply.substring(0, 2),
          lastTo: reply.substring(2, 4),
          moveIndex: nextIndex + 1,
          status: 'Good move! Keep going...',
        ));
      }
    } else {
      _game.undo();
      if (state.mode == PuzzleMode.rush) {
        final mistakes = state.rushMistakes + 1;
        emit(state.copyWith(rushMistakes: mistakes, boardFen: _game.fen));
        if (mistakes >= 3) {
          await _finishRushSession(emit);
        } else {
          final nextIdx = (state.rushScore + mistakes).clamp(0, _rushQueue.length - 1);
          _applyPuzzle(_rushQueue[nextIdx], emit);
        }
        return;
      }
      if (state.mode == PuzzleMode.battle && state.battleId != null) {
        _repository.submitBattleResult(battleId: state.battleId!, correct: false);
        emit(state.copyWith(boardFen: _game.fen));
        return;
      }

      final elapsed = DateTime.now().difference(_puzzleStartedAt).inMilliseconds;
      emit(state.copyWith(
        boardFen: _game.fen,
        failed: true,
        streak: 0,
        status: 'Incorrect move. Try again or view hint!',
      ));
      await _submitAttempt(
        puzzleId: p.id,
        solved: false,
        timeTakenMs: elapsed,
        submittedMoves: [playedUci],
      );
    }
  }

  Future<void> _onStartRush(PuzzleRushStarted event, Emitter<PuzzlesState> emit) async {
    _rushTimer?.cancel();
    _rushMode = event.rushMode;
    final initialSecs = _rushMode == '3min' ? 180 : _rushMode == '5min' ? 300 : 0;
    emit(state.copyWith(
      mode: PuzzleMode.rush,
      rushScore: 0,
      rushMistakes: 0,
      rushSecondsLeft: initialSecs,
      loading: true,
    ));

    final res = await _startRush(mode: _rushMode);
    switch (res) {
      case Success<List<PuzzleEntity>>(value: final list):
        _rushQueue = list;
        if (list.isNotEmpty) {
          _applyPuzzle(list.first, emit, mode: PuzzleMode.rush);
        } else {
          emit(state.copyWith(loading: false, status: 'No puzzles available'));
        }
        if (initialSecs > 0) {
          _rushTimer = Timer.periodic(const Duration(seconds: 1), (_) {
            add(const _PuzzleRushTicked());
          });
        }
      case Err<List<PuzzleEntity>>(failure: final f):
        emit(state.copyWith(loading: false, status: f.message));
    }
  }

  Future<void> _onRushTick(_PuzzleRushTicked event, Emitter<PuzzlesState> emit) async {
    if (state.mode != PuzzleMode.rush) {
      _rushTimer?.cancel();
      return;
    }
    if (state.rushSecondsLeft <= 1) {
      await _finishRushSession(emit);
    } else {
      emit(state.copyWith(rushSecondsLeft: state.rushSecondsLeft - 1));
    }
  }

  Future<void> _finishRushSession(Emitter<PuzzlesState> emit) async {
    _rushTimer?.cancel();
    final elapsed = _rushMode == '3min'
        ? 180 - state.rushSecondsLeft
        : _rushMode == '5min'
            ? 300 - state.rushSecondsLeft
            : 0;
    await _finishRush(
      mode: _rushMode,
      score: state.rushScore,
      mistakes: state.rushMistakes,
      durationSeconds: elapsed,
    );
    emit(state.copyWith(
      rushSecondsLeft: 0,
      solved: true,
      status: 'Puzzle Rush Finished! Score: ${state.rushScore}',
    ));
  }

  void _onToggleBattle(PuzzleBattleToggled event, Emitter<PuzzlesState> emit) {
    if (state.battleSearching) {
      _repository.cancelBattle();
    } else {
      _repository.findBattle();
    }
  }

  Future<void> _onLoadHistory(PuzzleHistoryRequested event, Emitter<PuzzlesState> emit) async {
    _rushTimer?.cancel();
    emit(state.copyWith(mode: PuzzleMode.history, loading: true));
    final res = await _getHistory();
    switch (res) {
      case Success<PuzzleHistoryEntity>(value: final h):
        emit(state.copyWith(loading: false, history: h));
      case Err<PuzzleHistoryEntity>(failure: final f):
        emit(state.copyWith(loading: false, status: f.message));
    }
  }

  void _onBattleSocket(_PuzzleBattleSocketReceived wrapper, Emitter<PuzzlesState> emit) {
    switch (wrapper.event) {
      case PuzzleBattleQueuedEvent():
        emit(state.copyWith(battleSearching: true));
      case PuzzleBattleCancelledEvent():
        emit(state.copyWith(battleSearching: false));
      case PuzzleBattleStartedEvent e:
        _rushQueue = e.puzzles;
        emit(state.copyWith(
          mode: PuzzleMode.battle,
          battleSearching: false,
          battleId: e.battleId,
          battlePlayers: e.players,
          clearBattleResult: true,
        ));
        if (e.puzzles.isNotEmpty) {
          _applyPuzzle(e.puzzles.first, emit, mode: PuzzleMode.battle);
        }
      case PuzzleBattleScoreEvent e:
        if (e.battleId != state.battleId) return;
        emit(state.copyWith(battlePlayers: e.players));
      case PuzzleBattleFinishedEvent e:
        if (e.battleId != state.battleId) return;
        final text = e.winnerId == null
            ? 'Draw!'
            : e.winnerId == _currentUserId
                ? 'You Won the Puzzle Battle!'
                : 'Opponent Won!';
        emit(state.copyWith(battleResult: text));
    }
  }

  @override
  Future<void> close() {
    _rushTimer?.cancel();
    _battleSub?.cancel();
    return super.close();
  }
}

