import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/entities/insights_entity.dart';
import '../../domain/repositories/i_insights_repository.dart';

class InsightsRepositoryImpl implements IInsightsRepository {
  const InsightsRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<InsightsEntity>> getMyInsights() async {
    try {
      final res = await _api.get('/api/users/me/insights');
      final ins = (res['insights'] as Map<String, dynamic>?) ?? const {};
      final summary = (ins['summary'] as Map<String, dynamic>?) ?? const {};
      final byColor = (summary['byColor'] as Map<String, dynamic>?) ?? const {};
      final w = (byColor['white'] as Map<String, dynamic>?) ?? const {};
      final b = (byColor['black'] as Map<String, dynamic>?) ?? const {};
      final tactics = (ins['tacticalWeaknesses'] as Map<String, dynamic>?) ?? const {};

      final openings = (ins['openings'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return OpeningStatEntity(
          eco: (m['eco'] ?? '').toString(),
          opening: (m['opening'] ?? '').toString(),
          games: ((m['games'] ?? 0) as num).toInt(),
          wins: ((m['wins'] ?? 0) as num).toInt(),
          draws: ((m['draws'] ?? 0) as num).toInt(),
          losses: ((m['losses'] ?? 0) as num).toInt(),
        );
      }).toList();

      final byTheme = (tactics['byTheme'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return TacticalThemeStatEntity(
          theme: (m['theme'] ?? 'Theme').toString(),
          attempts: ((m['attempts'] ?? 0) as num).toInt(),
          correct: ((m['correct'] ?? 0) as num).toInt(),
          accuracy: (m['accuracy'] ?? 0) as num,
        );
      }).toList();

      return Success(InsightsEntity(
        totalGames: ((summary['totalGames'] ?? 0) as num).toInt(),
        winRate: (summary['winRate'] ?? 0) as num,
        whiteWins: ((w['wins'] ?? 0) as num).toInt(),
        whiteDraws: ((w['draws'] ?? 0) as num).toInt(),
        whiteLosses: ((w['losses'] ?? 0) as num).toInt(),
        blackWins: ((b['wins'] ?? 0) as num).toInt(),
        blackDraws: ((b['draws'] ?? 0) as num).toInt(),
        blackLosses: ((b['losses'] ?? 0) as num).toInt(),
        puzzleAccuracy: (tactics['accuracy'] ?? 0) as num,
        puzzleCorrect: ((tactics['correct'] ?? 0) as num).toInt(),
        puzzleAttempts: ((tactics['attempts'] ?? 0) as num).toInt(),
        openings: openings,
        byTheme: byTheme,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

