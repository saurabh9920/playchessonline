import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/auth_user.dart';

abstract interface class IOnboardingRepository {
  Future<Result<AuthUser>> completeOnboarding({
    required String experienceLevel,
    required List<String> goals,
    required String preferredTimeControl,
    String? avatar,
  });
}

