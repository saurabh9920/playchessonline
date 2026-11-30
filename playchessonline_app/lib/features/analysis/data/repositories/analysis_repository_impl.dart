import 'dart:async';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/entities/game_review.dart';
import '../../domain/repositories/i_analysis_repository.dart';

class AnalysisRepositoryImpl implements IAnalysisRepository {
  AnalysisRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  GameReviewEntity _mapReview(Map<String, dynamic> json) {
    final summary = (json['summary'] ?? {}) as Map<String, dynamic>;
    final opening = json['opening'] as Map<String, dynamic>?;
    final list = (json['analysis'] ?? []) as List;
    return GameReviewEntity(
      whiteAccuracy: ((summary['whiteAccuracy'] ?? 100) as num).toDouble(),
      blackAccuracy: ((summary['blackAccuracy'] ?? 100) as num).toDouble(),
      openingName: opening?['name'] as String?,
      openingEco: opening?['eco'] as String?,
      moves: list.map((e) {
        final m = e as Map<String, dynamic>;
        final after = ((m['evalAfterCp'] ?? m['evalCp'] ?? 0) as num).toInt();
        final before = ((m['evalBeforeCp'] ?? after) as num).toInt();
        return AnalyzedMoveEntity(
          ply: (m['ply'] as num).toInt(),
          moveNumber: (m['moveNumber'] as num).toInt(),
          color: m['color'] as String,
          san: m['san'] as String,
          uci: m['uci'] as String,
          fen: (m['fen'] ?? m['fenAfter'] ?? '') as String,
          fenBefore: (m['fenBefore'] ?? '') as String,
          evalBeforeCp: before,
          evalAfterCp: after,
          bestMoveSan: (m['bestMoveSan'] ?? m['bestMove'] ?? m['san']) as String,
          bestMoveUci: (m['bestMove'] ?? '') as String,
          cpLoss: ((m['cpLoss'] ?? 0) as num).toInt(),
          classification: m['classification'] as String,
          principalVariation: (m['principalVariation'] as List<dynamic>? ?? const [])
              .map((x) => x.toString())
              .toList(),
        );
      }).toList(),
    );
  }

  @override
  Future<Result<GameReviewEntity>> analyzeGame({
    String? pgn,
    String? fen,
    int depth = 6,
  }) async {
    try {
      final jobRes = await _api.post('/api/analysis/jobs', {
        if (pgn != null && pgn.isNotEmpty) 'pgn': pgn,
        if (fen != null && fen.isNotEmpty) 'fen': fen,
        'depth': depth,
      });
      final job = jobRes['job'] as Map<String, dynamic>;
      final jobId = job['id'] as String;

      for (var i = 0; i < 40; i++) {
        final statusRes = await _api.get('/api/analysis/jobs/$jobId');
        final current = statusRes['job'] as Map<String, dynamic>;
        final status = current['status'] as String;
        if (status == 'completed') {
          return Success(_mapReview((current['result'] as Map<String, dynamic>?) ?? {}));
        }
        if (status == 'failed' || status == 'cancelled') {
          return Err(ServerFailure(current['errorMessage']?.toString() ?? 'Analysis $status'));
        }
        await Future.delayed(const Duration(milliseconds: 250));
      }

      final fallback = await _api.post('/api/games/analyze', {
        if (pgn != null && pgn.isNotEmpty) 'pgn': pgn,
        if (fen != null && fen.isNotEmpty) 'fen': fen,
        'depth': 2,
      });
      return Success(_mapReview(fallback));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<MistakeRetryResult>> verifyMistakeRetry({
    required String fen,
    required String playedMove,
    required String bestMove,
  }) async {
    try {
      final res = await _api.post('/api/analysis/mistake-retry', {
        'fen': fen,
        'playedMove': playedMove,
        'bestMove': bestMove,
      });
      return Success(MistakeRetryResult(
        correct: res['correct'] == true,
        playedSan: (res['playedSan'] ?? playedMove).toString(),
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<String>> validateFen(String fen) async {
    try {
      final res = await _api.post('/api/analysis/validate-fen', {'fen': fen});
      return Success(res['fen'] as String);
    } catch (e) {
      return Err(ValidationFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<OpeningExplorerEntity>> getOpeningExplorer({
    List<String> moves = const [],
    String? fen,
  }) async {
    try {
      final params = <String>[];
      if (moves.isNotEmpty) params.add('moves=${Uri.encodeComponent(moves.join(','))}');
      if (fen != null && fen.isNotEmpty) params.add('fen=${Uri.encodeComponent(fen)}');
      final q = params.isEmpty ? '' : '?${params.join('&')}';
      final data = await _api.get('/api/analysis/opening-explorer$q');
      final continuations = (data['continuations'] as List<dynamic>? ?? [])
          .map((e) {
            final m = e as Map<String, dynamic>;
            return OpeningContinuationEntity(
              san: m['san']?.toString() ?? '',
              games: ((m['games'] ?? 0) as num).toInt(),
            );
          })
          .toList();
      return Success(OpeningExplorerEntity(
        totalGames: ((data['totalGames'] ?? 0) as num).toInt(),
        continuations: continuations,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<List<SavedStudyEntity>>> getSavedStudies() async {
    try {
      final data = await _api.get('/api/analysis/saved');
      final list = (data['saved'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return SavedStudyEntity(
          id: m['id']?.toString() ?? '',
          title: m['title']?.toString() ?? 'Study',
          fen: m['fen']?.toString() ?? '',
          pgn: m['pgn']?.toString() ?? '',
        );
      }).toList();
      return Success(list);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> saveStudy({
    required String title,
    required String fen,
    String pgn = '',
  }) async {
    try {
      await _api.post('/api/analysis/saved', {
        'title': title,
        'fen': fen,
        'pgn': pgn,
      });
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<CoachExplanation>> askCoach({
    required String fen,
    String? playedMove,
    String? bestMove,
    int evalBeforeCp = 0,
    int evalAfterCp = 0,
    List<String> principalVariation = const [],
    String? question,
  }) async {
    try {
      final data = await _api.post('/api/analysis/coach', {
        'fen': fen,
        if (playedMove != null) 'playedMove': playedMove,
        if (bestMove != null) 'bestMove': bestMove,
        'evalBeforeCp': evalBeforeCp,
        'evalAfterCp': evalAfterCp,
        'principalVariation': principalVariation,
        if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
      });
      final coaching = data['coaching'] as Map<String, dynamic>;
      return Success(CoachExplanation.fromJson(coaching));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}
