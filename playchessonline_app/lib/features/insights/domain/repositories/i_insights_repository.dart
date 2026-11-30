import '../../../../core/error/failures.dart';
import '../entities/insights_entity.dart';

abstract interface class IInsightsRepository {
  Future<Result<InsightsEntity>> getMyInsights();
}

