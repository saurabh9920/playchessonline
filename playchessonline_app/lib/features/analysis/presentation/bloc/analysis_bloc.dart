import 'package:chess/chess.dart' as ch;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../domain/entities/game_review.dart';
import '../../domain/repositories/i_analysis_repository.dart';
import '../../domain/usecases/analysis_usecases.dart';

// --- Events ---
sealed class AnalysisEvent extends Equatable {
  const AnalysisEvent();
  @override
  List<Object?> get props => [];
}

final class AnalysisRunRequested extends AnalysisEvent {
  const AnalysisRunRequested({required this.pgn});
  final String pgn;
  @override
  List<Object?> get props => [pgn];
}

final class AnalysisPlyStepped extends AnalysisEvent {
  const AnalysisPlyStepped(this.plyIndex);
  final int plyIndex;
  @override
  List<Object?> get props => [plyIndex];
}

final class AnalysisBoardFlipped extends AnalysisEvent {
  const AnalysisBoardFlipped();
}

final class AnalysisMistakeRetryToggled extends AnalysisEvent {
  const AnalysisMistakeRetryToggled();
}

final class AnalysisMistakeRetryMoveSubmitted extends AnalysisEvent {
  const AnalysisMistakeRetryMoveSubmitted(this.move);
  final ChessMoveInput move;
}

final class AnalysisCustomFenLoaded extends AnalysisEvent {
  const AnalysisCustomFenLoaded(this.fen);
  final String fen;
}

final class AnalysisSavedStudiesLoaded extends AnalysisEvent {
  const AnalysisSavedStudiesLoaded();
}

final class AnalysisStudySaved extends AnalysisEvent {
  const AnalysisStudySaved({required this.title, required this.pgn});
  final String title;
  final String pgn;
}

// --- State ---
class AnalysisState extends Equatable {
  const AnalysisState({
    this.review,
    this.plyIndex = -1,
    this.boardFen = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
    this.analyzing = false,
    this.flipped = false,
    this.mistakeRetryMode = false,
    this.retryFeedback,
    this.openingExplorer,
    this.savedStudies = const [],
    this.errorMessage,
    this.infoMessage,
  });

  final GameReviewEntity? review;
  final int plyIndex;
  final String boardFen;
  final bool analyzing;
  final bool flipped;
  final bool mistakeRetryMode;
  final String? retryFeedback;
  final OpeningExplorerEntity? openingExplorer;
  final List<SavedStudyEntity> savedStudies;
  final String? errorMessage;
  final String? infoMessage;

  AnalyzedMoveEntity? get currentMove =>
      (review != null && plyIndex >= 0 && plyIndex < review!.moves.length)
          ? review!.moves[plyIndex]
          : null;

  AnalysisState copyWith({
    GameReviewEntity? review,
    int? plyIndex,
    String? boardFen,
    bool? analyzing,
    bool? flipped,
    bool? mistakeRetryMode,
    String? retryFeedback,
    bool clearRetryFeedback = false,
    OpeningExplorerEntity? openingExplorer,
    List<SavedStudyEntity>? savedStudies,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AnalysisState(
      review: review ?? this.review,
      plyIndex: plyIndex ?? this.plyIndex,
      boardFen: boardFen ?? this.boardFen,
      analyzing: analyzing ?? this.analyzing,
      flipped: flipped ?? this.flipped,
      mistakeRetryMode: mistakeRetryMode ?? this.mistakeRetryMode,
      retryFeedback: clearRetryFeedback ? null : (retryFeedback ?? this.retryFeedback),
      openingExplorer: openingExplorer ?? this.openingExplorer,
      savedStudies: savedStudies ?? this.savedStudies,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      infoMessage: clearInfo ? null : (infoMessage ?? this.infoMessage),
    );
  }

  @override
  List<Object?> get props => [
        review,
        plyIndex,
        boardFen,
        analyzing,
        flipped,
        mistakeRetryMode,
        retryFeedback,
        openingExplorer,
        savedStudies,
        errorMessage,
        infoMessage,
      ];
}

// --- BLoC ---
class AnalysisBloc extends Bloc<AnalysisEvent, AnalysisState> {
  AnalysisBloc({required IAnalysisRepository repository})
      : _analyzeGame = AnalyzeGameUseCase(repository),
        _verifyRetry = VerifyMistakeRetryUseCase(repository),
        _validateFen = ValidateFenUseCase(repository),
        _getExplorer = GetOpeningExplorerUseCase(repository),
        _getSaved = GetSavedStudiesUseCase(repository),
        _saveStudy = SaveStudyUseCase(repository),
        super(const AnalysisState()) {
    on<AnalysisRunRequested>(_onRun);
    on<AnalysisPlyStepped>(_onStep);
    on<AnalysisBoardFlipped>((_, emit) => emit(state.copyWith(flipped: !state.flipped)));
    on<AnalysisMistakeRetryToggled>(_onToggleRetry);
    on<AnalysisMistakeRetryMoveSubmitted>(_onRetryMove);
    on<AnalysisCustomFenLoaded>(_onLoadFen);
    on<AnalysisSavedStudiesLoaded>(_onLoadSaved);
    on<AnalysisStudySaved>(_onSaveStudy);
  }

  final AnalyzeGameUseCase _analyzeGame;
  final VerifyMistakeRetryUseCase _verifyRetry;
  final ValidateFenUseCase _validateFen;
  final GetOpeningExplorerUseCase _getExplorer;
  final GetSavedStudiesUseCase _getSaved;
  final SaveStudyUseCase _saveStudy;

  String _fenForPly(GameReviewEntity? review, int idx, {bool retry = false}) {
    if (review == null || idx < 0 || idx >= review.moves.length) {
      return ch.Chess().fen;
    }
    if (retry && review.moves[idx].fenBefore.isNotEmpty) {
      return review.moves[idx].fenBefore;
    }
    return review.moves[idx].fen;
  }

  Future<void> _onRun(AnalysisRunRequested event, Emitter<AnalysisState> emit) async {
    emit(state.copyWith(analyzing: true, mistakeRetryMode: false, clearRetryFeedback: true, clearError: true));
    final res = await _analyzeGame(pgn: event.pgn.trim(), depth: 6);
    switch (res) {
      case Success<GameReviewEntity>(value: final review):
        final idx = review.moves.isNotEmpty ? 0 : -1;
        emit(state.copyWith(
          analyzing: false,
          review: review,
          plyIndex: idx,
          boardFen: _fenForPly(review, idx),
        ));
        if (idx >= 0) {
          final prefix = review.moves.take(idx + 1).map((m) => m.san).toList();
          final expRes = await _getExplorer(moves: prefix);
          if (expRes case Success<OpeningExplorerEntity>(value: final exp)) {
            emit(state.copyWith(openingExplorer: exp));
          }
        }
      case Err<GameReviewEntity>(failure: final f):
        emit(state.copyWith(analyzing: false, errorMessage: f.message));
    }
  }

  Future<void> _onStep(AnalysisPlyStepped event, Emitter<AnalysisState> emit) async {
    final review = state.review;
    if (review == null) return;
    final idx = event.plyIndex.clamp(-1, review.moves.length - 1);
    emit(state.copyWith(
      plyIndex: idx,
      mistakeRetryMode: false,
      clearRetryFeedback: true,
      boardFen: _fenForPly(review, idx),
    ));
    if (idx >= 0) {
      final prefix = review.moves.take(idx + 1).map((m) => m.san).toList();
      final expRes = await _getExplorer(moves: prefix);
      if (expRes case Success<OpeningExplorerEntity>(value: final exp)) {
        emit(state.copyWith(openingExplorer: exp));
      }
    }
  }

  void _onToggleRetry(AnalysisMistakeRetryToggled event, Emitter<AnalysisState> emit) {
    final next = !state.mistakeRetryMode;
    emit(state.copyWith(
      mistakeRetryMode: next,
      retryFeedback: next ? 'Find the better move on the board!' : null,
      clearRetryFeedback: !next,
      boardFen: _fenForPly(state.review, state.plyIndex, retry: next),
    ));
  }

  Future<void> _onRetryMove(
    AnalysisMistakeRetryMoveSubmitted event,
    Emitter<AnalysisState> emit,
  ) async {
    final current = state.currentMove;
    if (!state.mistakeRetryMode || current == null) return;
    final uci = '${event.move.from}${event.move.to}${event.move.promotion ?? ''}';
    final res = await _verifyRetry(
      fen: current.fenBefore.isNotEmpty ? current.fenBefore : state.boardFen,
      playedMove: uci,
      bestMove: current.bestMoveUci.isNotEmpty ? current.bestMoveUci : current.bestMoveSan,
    );
    switch (res) {
      case Success<MistakeRetryResult>(value: final r):
        emit(state.copyWith(
          mistakeRetryMode: !r.correct,
          boardFen: r.correct ? _fenForPly(state.review, state.plyIndex) : state.boardFen,
          retryFeedback: r.correct
              ? 'Correct! ${r.playedSan} is the engine best move!'
              : 'Not quite (${r.playedSan}). Try finding ${current.bestMoveSan}.',
        ));
      case Err<MistakeRetryResult>(failure: final f):
        emit(state.copyWith(retryFeedback: f.message));
    }
  }

  Future<void> _onLoadFen(AnalysisCustomFenLoaded event, Emitter<AnalysisState> emit) async {
    final res = await _validateFen(event.fen);
    switch (res) {
      case Success<String>(value: final validFen):
        emit(state.copyWith(mistakeRetryMode: false, boardFen: validFen, clearError: true));
      case Err<String>(failure: final f):
        emit(state.copyWith(errorMessage: f.message));
    }
  }

  Future<void> _onLoadSaved(AnalysisSavedStudiesLoaded event, Emitter<AnalysisState> emit) async {
    final res = await _getSaved();
    if (res case Success<List<SavedStudyEntity>>(value: final list)) {
      emit(state.copyWith(savedStudies: list));
    }
  }

  Future<void> _onSaveStudy(AnalysisStudySaved event, Emitter<AnalysisState> emit) async {
    final title = event.title.trim().isEmpty
        ? (state.review?.openingName ?? 'Saved Position')
        : event.title.trim();
    final res = await _saveStudy(title: title, fen: state.boardFen, pgn: event.pgn.trim());
    switch (res) {
      case Success<void>():
        emit(state.copyWith(infoMessage: 'Analysis study saved'));
        add(const AnalysisSavedStudiesLoaded());
      case Err<void>(failure: final f):
        emit(state.copyWith(errorMessage: f.message));
    }
  }
}

