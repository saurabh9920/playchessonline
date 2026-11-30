import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/repositories/i_subscription_repository.dart';

class SubscriptionRepositoryImpl implements ISubscriptionRepository {
  const SubscriptionRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<BillingOverviewData>> loadPlans() async {
    try {
      final plansRes = await _api.get('/api/billing/plans');
      final subRes = await _api.get('/api/billing/subscription');
      final plans = (plansRes['plans'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return SubscriptionPlanEntity(
          id: (m['id'] ?? '') as String,
          name: (m['name'] ?? '') as String,
          billingInterval: (m['billingInterval'] ?? 'monthly') as String,
          priceMinor: ((m['priceMinor'] ?? 0) as num).toInt(),
          currency: (m['currency'] ?? 'USD') as String,
          entitlements: (m['entitlements'] as Map<String, dynamic>?) ?? const {},
        );
      }).toList();
      final sub = subRes['subscription'] as Map<String, dynamic>?;
      return Success(BillingOverviewData(
        subscriptionEnabled: plansRes['subscriptionEnabled'] == true,
        currentPlanId: (sub?['planId'] ?? 'plan-free') as String,
        plans: plans,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> checkout(String planId) async {
    try {
      await _api.post('/api/billing/checkout', {'planId': planId});
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

