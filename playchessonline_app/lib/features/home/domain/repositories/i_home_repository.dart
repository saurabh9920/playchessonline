import '../../../../core/error/failures.dart';
import '../entities/home_dashboard_data.dart';

abstract interface class IHomeRepository {
  Future<Result<HomeDashboardData>> loadDashboard({String? userId});
}

