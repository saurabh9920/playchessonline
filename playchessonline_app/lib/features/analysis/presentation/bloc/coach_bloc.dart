import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../domain/repositories/i_analysis_repository.dart';
import '../../domain/usecases/analysis_usecases.dart';

sealed class CoachEvent extends Equatable {
  const CoachEvent();
  @override
  List<Object?> get props => [];
}

final class CoachAsked extends CoachEvent {
  const CoachAsked({
    required this.fen,
    this.playedMove,
    this.bestMove,
    this.evalBeforeCp = 0,
    this.evalAfterCp = 0,
    this.principalVariation = const [],
    this.question,
  });

  final String fen;
  final String? playedMove;
  final String? bestMove;
  final int evalBeforeCp;
  final int evalAfterCp;
  final List<String> principalVariation;
  final String? question;
}

class CoachState extends Equatable {
  const CoachState({this.loading = false, this.explanation, this.error});

  final bool loading;
  final CoachExplanation? explanation;
  final String? error;

  @override
  List<Object?> get props => [loading, explanation, error];
}

class CoachBloc extends Bloc<CoachEvent, CoachState> {
  CoachBloc({required AskCoachUseCase askCoach})
      : _askCoach = askCoach,
        super(const CoachState()) {
    on<CoachAsked>(_onAsked);
  }

  final AskCoachUseCase _askCoach;

  Future<void> _onAsked(CoachAsked event, Emitter<CoachState> emit) async {
    emit(CoachState(loading: true, explanation: state.explanation));
    final result = await _askCoach(
      fen: event.fen,
      playedMove: event.playedMove,
      bestMove: event.bestMove,
      evalBeforeCp: event.evalBeforeCp,
      evalAfterCp: event.evalAfterCp,
      principalVariation: event.principalVariation,
      question: event.question,
    );
    switch (result) {
      case Success<CoachExplanation>(value: final value):
        emit(CoachState(loading: false, explanation: value));
      case Err<CoachExplanation>(failure: final f):
        emit(CoachState(loading: false, error: f.message));
    }
  }
}

