import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../domain/repositories/i_subscription_repository.dart';
import '../bloc/subscription_bloc.dart';

class SubscriptionScreen extends StatelessWidget {
  const SubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => SubscriptionBloc(repository: ctx.read<ISubscriptionRepository>())
        ..add(const SubscriptionLoaded()),
      child: const _SubscriptionView(),
    );
  }
}

class _SubscriptionView extends StatelessWidget {
  const _SubscriptionView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Membership (Optional)')),
      body: BlocConsumer<SubscriptionBloc, SubscriptionState>(
        listenWhen: (prev, curr) => curr.toastMessage != null && curr.toastMessage != prev.toastMessage,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toastMessage!)));
        },
        builder: (context, state) {
          if (state.loading && state.data == null) {
            return const Center(child: CircularProgressIndicator(color: ChessColors.green));
          }
          final data = state.data;
          if (data == null) return const SizedBox.shrink();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: ChessColors.panel,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: ChessColors.border),
                ),
                child: Text(
                  data.subscriptionEnabled
                      ? 'Subscription quotas are enabled. Active plan: ${data.currentPlanId}'
                      : 'Subscription mode is currently OPTIONAL on the server — all features are unlocked for free!',
                  style: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 14),
              ...data.plans.map((p) {
                final price = p.priceMinor / 100.0;
                final isCurrent = data.currentPlanId == p.id;
                return Card(
                  color: ChessColors.panel,
                  child: ListTile(
                    title: Text('${p.name} (\$${price.toStringAsFixed(2)}/${p.billingInterval})'),
                    subtitle: Text('Entitlements: ${p.entitlements}'),
                    trailing: isCurrent
                        ? const Chip(label: Text('Current'))
                        : ElevatedButton(
                            onPressed: () =>
                                context.read<SubscriptionBloc>().add(SubscriptionPlanSelected(p.id)),
                            child: const Text('Select'),
                          ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
