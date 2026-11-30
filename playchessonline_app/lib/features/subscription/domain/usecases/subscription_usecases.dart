import '../../../../core/error/failures.dart';
import '../entities/subscription_plan.dart';
import '../repositories/i_subscription_repository.dart';

class LoadBillingPlansUseCase {
  const LoadBillingPlansUseCase(this._repository);
  final ISubscriptionRepository _repository;
  Future<Result<BillingOverviewData>> call() => _repository.loadPlans();
}

class CheckoutPlanUseCase {
  const CheckoutPlanUseCase(this._repository);
  final ISubscriptionRepository _repository;
  Future<Result<void>> call(String planId) => _repository.checkout(planId);
}

