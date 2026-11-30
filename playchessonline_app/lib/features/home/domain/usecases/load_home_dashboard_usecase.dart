import '../../../../core/error/failures.dart';
import '../entities/home_dashboard_data.dart';
import '../repositories/i_home_repository.dart';

class LoadHomeDashboardUseCase {
  const LoadHomeDashboardUseCase(this._repository);
  final IHomeRepository _repository;

  Future<Result<HomeDashboardData>> call({String? userId}) =>
      _repository.loadDashboard(userId: userId);
}

