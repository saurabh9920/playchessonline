import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../repositories/i_onboarding_repository.dart';

class CompleteOnboardingUseCase {
  const CompleteOnboardingUseCase(this._repository);
  final IOnboardingRepository _repository;

  Future<Result<AuthUser>> call({
    required String experienceLevel,
    required List<String> goals,
    required String preferredTimeControl,
    String? avatar,
  }) {
    return _repository.completeOnboarding(
      experienceLevel: experienceLevel,
      goals: goals,
      preferredTimeControl: preferredTimeControl,
      avatar: avatar,
    );
  }
}

