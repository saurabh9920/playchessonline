import '../../../../core/error/failures.dart';
import '../entities/game_review.dart';

class CoachExplanation {
  const CoachExplanation({
    required this.concept,
    required this.classification,
    required this.explanation,
    required this.bestMoveRationale,
    required this.playedMoveConsequences,
    required this.suggestedPracticeTopic,
    this.validatedPv = const [],
    this.cached = false,
  });

  final String concept;
  final String classification;
  final String explanation;
  final String bestMoveRationale;
  final String playedMoveConsequences;
  final String suggestedPracticeTopic;
  final List<String> validatedPv;
  final bool cached;

  factory CoachExplanation.fromJson(Map<String, dynamic> json) {
    return CoachExplanation(
      concept: json['concept'] as String? ?? '',
      classification: json['classification'] as String? ?? '',
      explanation: json['explanation'] as String? ?? '',
      bestMoveRationale: json['bestMoveRationale'] as String? ?? '',
      playedMoveConsequences: json['playedMoveConsequences'] as String? ?? '',
      suggestedPracticeTopic: json['suggestedPracticeTopic'] as String? ?? '',
      validatedPv: (json['validatedPv'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      cached: json['cached'] as bool? ?? false,
    );
  }
}

abstract interface class IAnalysisRepository {
  Future<Result<GameReviewEntity>> analyzeGame({
    String? pgn,
    String? fen,
    int depth = 6,
  });
  Future<Result<MistakeRetryResult>> verifyMistakeRetry({
    required String fen,
    required String playedMove,
    required String bestMove,
  });
  Future<Result<String>> validateFen(String fen);
  Future<Result<OpeningExplorerEntity>> getOpeningExplorer({
    List<String> moves = const [],
    String? fen,
  });
  Future<Result<List<SavedStudyEntity>>> getSavedStudies();
  Future<Result<void>> saveStudy({
    required String title,
    required String fen,
    String pgn = '',
  });
  Future<Result<CoachExplanation>> askCoach({
    required String fen,
    String? playedMove,
    String? bestMove,
    int evalBeforeCp = 0,
    int evalAfterCp = 0,
    List<String> principalVariation = const [],
    String? question,
  });
}
