import '../../../../core/error/failures.dart';
import '../entities/insights_entity.dart';
import '../repositories/i_insights_repository.dart';

class GetMyInsightsUseCase {
  const GetMyInsightsUseCase(this._repository);
  final IInsightsRepository _repository;
  Future<Result<InsightsEntity>> call() => _repository.getMyInsights();
}

