import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/insights_entity.dart';
import '../../domain/usecases/get_insights_usecase.dart';

sealed class InsightsEvent extends Equatable {
  const InsightsEvent();
  @override
  List<Object?> get props => [];
}

final class InsightsRequested extends InsightsEvent {
  const InsightsRequested();
}

sealed class InsightsState extends Equatable {
  const InsightsState();
  @override
  List<Object?> get props => [];
}

final class InsightsLoading extends InsightsState {
  const InsightsLoading();
}

final class InsightsLoaded extends InsightsState {
  const InsightsLoaded(this.insights);
  final InsightsEntity insights;
  @override
  List<Object?> get props => [insights];
}

final class InsightsError extends InsightsState {
  const InsightsError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class InsightsBloc extends Bloc<InsightsEvent, InsightsState> {
  InsightsBloc({required GetMyInsightsUseCase getInsights})
      : _getInsights = getInsights,
        super(const InsightsLoading()) {
    on<InsightsRequested>(_onLoad);
  }

  final GetMyInsightsUseCase _getInsights;

  Future<void> _onLoad(InsightsRequested event, Emitter<InsightsState> emit) async {
    emit(const InsightsLoading());
    final res = await _getInsights();
    switch (res) {
      case Success<InsightsEntity>(value: final ins):
        emit(InsightsLoaded(ins));
      case Err<InsightsEntity>(failure: final f):
        emit(InsightsError(f.message));
    }
  }
}

