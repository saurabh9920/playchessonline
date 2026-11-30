import '../../../../core/error/failures.dart';
import '../entities/puzzle_entity.dart';

abstract interface class IPuzzleRepository {
  Future<Result<PuzzleEntity>> getDailyPuzzle();
  Future<Result<List<PuzzleThemeEntity>>> getThemes();
  Future<Result<PuzzleEntity>> getNextPuzzle({
    required int rating,
    String? excludeId,
    String? theme,
  });
  Future<Result<void>> submitAttempt({
    required String puzzleId,
    required bool solved,
    int timeTakenMs = 0,
    List<String> submittedMoves = const [],
  });
  Future<Result<PuzzleHistoryEntity>> getHistory();
  Future<Result<List<PuzzleEntity>>> startRush({String mode = '3min'});
  Future<Result<void>> finishRush({
    required String mode,
    required int score,
    required int mistakes,
    required int durationSeconds,
  });

  Stream<PuzzleBattleSocketEvent> watchBattleEvents();
  void findBattle();
  void cancelBattle();
  void submitBattleResult({required String battleId, required bool correct});
}

