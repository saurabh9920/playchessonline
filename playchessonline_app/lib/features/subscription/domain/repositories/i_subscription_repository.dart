import '../../../../core/error/failures.dart';
import '../entities/subscription_plan.dart';

abstract interface class ISubscriptionRepository {
  Future<Result<BillingOverviewData>> loadPlans();
  Future<Result<void>> checkout(String planId);
}

