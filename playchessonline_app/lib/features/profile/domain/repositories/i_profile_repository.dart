import '../../../../core/error/failures.dart';
import '../entities/profile_data.dart';

abstract interface class IProfileRepository {
  Future<Result<ProfileDashboardData>> loadProfileDashboard({
    String? userId,
    required String category,
  });
  Future<Result<void>> updateProfile({
    required String avatar,
    required String country,
    required String bio,
  });
  Future<Result<bool>> toggleTwoFactor(bool enabled);
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<Result<void>> markAllNotificationsRead();
}

