import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../play/data/models/play_models.dart';
import '../../../play/domain/entities/chess_game.dart';
import '../../domain/entities/home_dashboard_data.dart';
import '../../domain/repositories/i_home_repository.dart';

class HomeRepositoryImpl implements IHomeRepository {
  const HomeRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<HomeDashboardData>> loadDashboard({String? userId}) async {
    try {
      final dailyFuture = _api.get('/api/puzzles/daily').catchError((_) => <String, dynamic>{});
      final query = userId != null ? '?userId=$userId' : '';
      final gamesFuture = _api.get('/api/games$query').catchError((_) => <String, dynamic>{});
      final billingFuture = _api.get('/api/billing/status').catchError((_) => <String, dynamic>{});

      final results = await Future.wait([dailyFuture, gamesFuture, billingFuture]);
      final dailyMap = results[0]['puzzle'] as Map<String, dynamic>?;
      final gamesList = (results[1]['games'] as List<dynamic>? ?? [])
          .map((e) => PlayModels.gameFromJson(e as Map<String, dynamic>))
          .take(5)
          .toList();
      final subEnabled = results[2]['subscriptionEnabled'] == true;

      return Success(HomeDashboardData(
        dailyPuzzleTitle: dailyMap?['title'] as String?,
        recentGames: List<GameRecordEntity>.from(gamesList),
        subscriptionEnabled: subEnabled,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

