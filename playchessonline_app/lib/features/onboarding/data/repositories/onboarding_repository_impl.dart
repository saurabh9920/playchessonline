import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../../auth/data/models/auth_user_model.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../domain/repositories/i_onboarding_repository.dart';

class OnboardingRepositoryImpl implements IOnboardingRepository {
  const OnboardingRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<AuthUser>> completeOnboarding({
    required String experienceLevel,
    required List<String> goals,
    required String preferredTimeControl,
    String? avatar,
  }) async {
    try {
      final data = await _api.post('/api/users/onboarding', {
        'experienceLevel': experienceLevel,
        'goals': goals,
        'preferredTimeControl': preferredTimeControl,
        if (avatar != null) 'avatar': avatar,
      });
      return Success(AuthUserModel.fromJson(data['user'] as Map<String, dynamic>));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

