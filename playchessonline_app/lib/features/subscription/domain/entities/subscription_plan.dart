import 'package:equatable/equatable.dart';

class SubscriptionPlanEntity extends Equatable {
  const SubscriptionPlanEntity({
    required this.id,
    required this.name,
    required this.billingInterval,
    required this.priceMinor,
    required this.currency,
    this.entitlements = const {},
  });

  final String id;
  final String name;
  final String billingInterval;
  final int priceMinor;
  final String currency;
  final Map<String, dynamic> entitlements;

  @override
  List<Object?> get props => [id, name, billingInterval, priceMinor, currency, entitlements];
}

class BillingOverviewData extends Equatable {
  const BillingOverviewData({
    required this.subscriptionEnabled,
    required this.currentPlanId,
    this.plans = const [],
  });

  final bool subscriptionEnabled;
  final String currentPlanId;
  final List<SubscriptionPlanEntity> plans;

  @override
  List<Object?> get props => [subscriptionEnabled, currentPlanId, plans];
}
