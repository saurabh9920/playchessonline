import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/home_dashboard_data.dart';
import '../../domain/usecases/load_home_dashboard_usecase.dart';

sealed class HomeEvent extends Equatable {
  const HomeEvent();
  @override
  List<Object?> get props => [];
}

final class HomeDashboardRequested extends HomeEvent {
  const HomeDashboardRequested({this.userId});
  final String? userId;
}

sealed class HomeState extends Equatable {
  const HomeState();
  @override
  List<Object?> get props => [];
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

final class HomeLoaded extends HomeState {
  const HomeLoaded(this.data);
  final HomeDashboardData data;
  @override
  List<Object?> get props => [data];
}

final class HomeError extends HomeState {
  const HomeError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({required LoadHomeDashboardUseCase loadDashboard})
      : _loadDashboard = loadDashboard,
        super(const HomeLoading()) {
    on<HomeDashboardRequested>(_onLoad);
  }

  final LoadHomeDashboardUseCase _loadDashboard;

  Future<void> _onLoad(HomeDashboardRequested event, Emitter<HomeState> emit) async {
    emit(const HomeLoading());
    final res = await _loadDashboard(userId: event.userId);
    switch (res) {
      case Success<HomeDashboardData>(value: final data):
        emit(HomeLoaded(data));
      case Err<HomeDashboardData>(failure: final f):
        emit(HomeError(f.message));
    }
  }
}

