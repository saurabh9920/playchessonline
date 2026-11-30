import '../../../../core/error/failures.dart';
import '../entities/puzzle_entity.dart';
import '../repositories/i_puzzle_repository.dart';

class GetDailyPuzzleUseCase {
  const GetDailyPuzzleUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<PuzzleEntity>> call() => _repository.getDailyPuzzle();
}

class GetPuzzleThemesUseCase {
  const GetPuzzleThemesUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<List<PuzzleThemeEntity>>> call() => _repository.getThemes();
}

class GetNextPuzzleUseCase {
  const GetNextPuzzleUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<PuzzleEntity>> call({
    required int rating,
    String? excludeId,
    String? theme,
  }) =>
      _repository.getNextPuzzle(rating: rating, excludeId: excludeId, theme: theme);
}

class SubmitPuzzleAttemptUseCase {
  const SubmitPuzzleAttemptUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<void>> call({
    required String puzzleId,
    required bool solved,
    int timeTakenMs = 0,
    List<String> submittedMoves = const [],
  }) =>
      _repository.submitAttempt(
        puzzleId: puzzleId,
        solved: solved,
        timeTakenMs: timeTakenMs,
        submittedMoves: submittedMoves,
      );
}

class GetPuzzleHistoryUseCase {
  const GetPuzzleHistoryUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<PuzzleHistoryEntity>> call() => _repository.getHistory();
}

class StartPuzzleRushUseCase {
  const StartPuzzleRushUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<List<PuzzleEntity>>> call({String mode = '3min'}) =>
      _repository.startRush(mode: mode);
}

class FinishPuzzleRushUseCase {
  const FinishPuzzleRushUseCase(this._repository);
  final IPuzzleRepository _repository;
  Future<Result<void>> call({
    required String mode,
    required int score,
    required int mistakes,
    required int durationSeconds,
  }) =>
      _repository.finishRush(
        mode: mode,
        score: score,
        mistakes: mistakes,
        durationSeconds: durationSeconds,
      );
}

