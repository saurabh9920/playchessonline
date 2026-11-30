import '../../../../core/error/failures.dart';
import '../entities/game_review.dart';
import '../repositories/i_analysis_repository.dart';

class AskCoachUseCase {
  const AskCoachUseCase(this._repository);
  final IAnalysisRepository _repository;

  Future<Result<CoachExplanation>> call({
    required String fen,
    String? playedMove,
    String? bestMove,
    int evalBeforeCp = 0,
    int evalAfterCp = 0,
    List<String> principalVariation = const [],
    String? question,
  }) {
    if (fen.trim().isEmpty) {
      return Future.value(const Err(ValidationFailure('FEN is required')));
    }
    return _repository.askCoach(
      fen: fen.trim(),
      playedMove: playedMove,
      bestMove: bestMove,
      evalBeforeCp: evalBeforeCp,
      evalAfterCp: evalAfterCp,
      principalVariation: principalVariation,
      question: question,
    );
  }
}

class AnalyzeGameUseCase {
  const AnalyzeGameUseCase(this._repository);
  final IAnalysisRepository _repository;

  Future<Result<GameReviewEntity>> call({String? pgn, String? fen, int depth = 6}) =>
      _repository.analyzeGame(pgn: pgn, fen: fen, depth: depth);
}

class VerifyMistakeRetryUseCase {
  const VerifyMistakeRetryUseCase(this._repository);
  final IAnalysisRepository _repository;

  Future<Result<MistakeRetryResult>> call({
    required String fen,
    required String playedMove,
    required String bestMove,
  }) =>
      _repository.verifyMistakeRetry(fen: fen, playedMove: playedMove, bestMove: bestMove);
}

class ValidateFenUseCase {
  const ValidateFenUseCase(this._repository);
  final IAnalysisRepository _repository;
  Future<Result<String>> call(String fen) => _repository.validateFen(fen);
}

class GetOpeningExplorerUseCase {
  const GetOpeningExplorerUseCase(this._repository);
  final IAnalysisRepository _repository;
  Future<Result<OpeningExplorerEntity>> call({List<String> moves = const [], String? fen}) =>
      _repository.getOpeningExplorer(moves: moves, fen: fen);
}

class GetSavedStudiesUseCase {
  const GetSavedStudiesUseCase(this._repository);
  final IAnalysisRepository _repository;
  Future<Result<List<SavedStudyEntity>>> call() => _repository.getSavedStudies();
}

class SaveStudyUseCase {
  const SaveStudyUseCase(this._repository);
  final IAnalysisRepository _repository;
  Future<Result<void>> call({required String title, required String fen, String pgn = ''}) =>
      _repository.saveStudy(title: title, fen: fen, pgn: pgn);
}

