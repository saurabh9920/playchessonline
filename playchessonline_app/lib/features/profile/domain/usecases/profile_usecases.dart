import '../../../../core/error/failures.dart';
import '../entities/profile_data.dart';
import '../repositories/i_profile_repository.dart';

class LoadProfileDashboardUseCase {
  const LoadProfileDashboardUseCase(this._repository);
  final IProfileRepository _repository;
  Future<Result<ProfileDashboardData>> call({String? userId, required String category}) =>
      _repository.loadProfileDashboard(userId: userId, category: category);
}

class UpdateProfileUseCase {
  const UpdateProfileUseCase(this._repository);
  final IProfileRepository _repository;
  Future<Result<void>> call({required String avatar, required String country, required String bio}) =>
      _repository.updateProfile(avatar: avatar, country: country, bio: bio);
}

class ToggleTwoFactorUseCase {
  const ToggleTwoFactorUseCase(this._repository);
  final IProfileRepository _repository;
  Future<Result<bool>> call(bool enabled) => _repository.toggleTwoFactor(enabled);
}

class ChangePasswordUseCase {
  const ChangePasswordUseCase(this._repository);
  final IProfileRepository _repository;
  Future<Result<void>> call({required String currentPassword, required String newPassword}) =>
      _repository.changePassword(currentPassword: currentPassword, newPassword: newPassword);
}

class MarkNotificationsReadUseCase {
  const MarkNotificationsReadUseCase(this._repository);
  final IProfileRepository _repository;
  Future<Result<void>> call() => _repository.markAllNotificationsRead();
}

