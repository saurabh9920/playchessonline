import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/repositories/i_subscription_repository.dart';
import '../../domain/usecases/subscription_usecases.dart';

sealed class SubscriptionEvent extends Equatable {
  const SubscriptionEvent();
  @override
  List<Object?> get props => [];
}

final class SubscriptionLoaded extends SubscriptionEvent {
  const SubscriptionLoaded();
}

final class SubscriptionPlanSelected extends SubscriptionEvent {
  const SubscriptionPlanSelected(this.planId);
  final String planId;
}

class SubscriptionState extends Equatable {
  const SubscriptionState({
    this.loading = true,
    this.data,
    this.toastMessage,
  });

  final bool loading;
  final BillingOverviewData? data;
  final String? toastMessage;

  @override
  List<Object?> get props => [loading, data, toastMessage];
}

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  SubscriptionBloc({required ISubscriptionRepository repository})
      : _load = LoadBillingPlansUseCase(repository),
        _checkout = CheckoutPlanUseCase(repository),
        super(const SubscriptionState()) {
    on<SubscriptionLoaded>(_onLoad);
    on<SubscriptionPlanSelected>(_onSelect);
  }

  final LoadBillingPlansUseCase _load;
  final CheckoutPlanUseCase _checkout;

  Future<void> _onLoad(SubscriptionLoaded event, Emitter<SubscriptionState> emit) async {
    emit(SubscriptionState(loading: true, data: state.data));
    final res = await _load();
    switch (res) {
      case Success<BillingOverviewData>(value: final d):
        emit(SubscriptionState(loading: false, data: d));
      case Err<BillingOverviewData>(failure: final f):
        emit(SubscriptionState(loading: false, data: state.data, toastMessage: f.message));
    }
  }

  Future<void> _onSelect(SubscriptionPlanSelected event, Emitter<SubscriptionState> emit) async {
    final res = await _checkout(event.planId);
    switch (res) {
      case Success<void>():
        emit(SubscriptionState(loading: true, data: state.data, toastMessage: 'Activated ${event.planId}'));
        add(const SubscriptionLoaded());
      case Err<void>(failure: final f):
        emit(SubscriptionState(loading: false, data: state.data, toastMessage: f.message));
    }
  }
}

