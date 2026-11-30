import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../domain/usecases/complete_onboarding_usecase.dart';

sealed class OnboardingEvent extends Equatable {
  const OnboardingEvent();
  @override
  List<Object?> get props => [];
}

final class OnboardingSubmitted extends OnboardingEvent {
  const OnboardingSubmitted({
    required this.experienceLevel,
    required this.goals,
    required this.preferredTimeControl,
    required this.avatar,
  });

  final String experienceLevel;
  final List<String> goals;
  final String preferredTimeControl;
  final String avatar;

  @override
  List<Object?> get props => [experienceLevel, goals, preferredTimeControl, avatar];
}

sealed class OnboardingState extends Equatable {
  const OnboardingState();
  @override
  List<Object?> get props => [];
}

final class OnboardingIdle extends OnboardingState {
  const OnboardingIdle();
}

final class OnboardingSubmitting extends OnboardingState {
  const OnboardingSubmitting();
}

final class OnboardingCompleted extends OnboardingState {
  const OnboardingCompleted(this.user);
  final AuthUser user;
  @override
  List<Object?> get props => [user];
}

final class OnboardingError extends OnboardingState {
  const OnboardingError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class OnboardingBloc extends Bloc<OnboardingEvent, OnboardingState> {
  OnboardingBloc({required CompleteOnboardingUseCase completeOnboarding})
      : _completeOnboarding = completeOnboarding,
        super(const OnboardingIdle()) {
    on<OnboardingSubmitted>(_onSubmitted);
  }

  final CompleteOnboardingUseCase _completeOnboarding;

  Future<void> _onSubmitted(
    OnboardingSubmitted event,
    Emitter<OnboardingState> emit,
  ) async {
    emit(const OnboardingSubmitting());
    final res = await _completeOnboarding(
      experienceLevel: event.experienceLevel,
      goals: event.goals,
      preferredTimeControl: event.preferredTimeControl,
      avatar: event.avatar,
    );
    switch (res) {
      case Success<AuthUser>(value: final user):
        emit(OnboardingCompleted(user));
      case Err<AuthUser>(failure: final f):
        emit(OnboardingError(f.message));
    }
  }
}

