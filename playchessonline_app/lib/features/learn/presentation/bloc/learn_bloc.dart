import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../domain/entities/course_entity.dart';
import '../../domain/repositories/i_learn_repository.dart';
import '../../domain/usecases/learn_usecases.dart';

// --- Events ---
sealed class LearnEvent extends Equatable {
  const LearnEvent();
  @override
  List<Object?> get props => [];
}

final class LearnOverviewRequested extends LearnEvent {
  const LearnOverviewRequested();
}

final class LearnLessonOpened extends LearnEvent {
  const LearnLessonOpened({
    required this.id,
    required this.title,
    required this.fen,
    required this.prompt,
  });
  final String id;
  final String title;
  final String fen;
  final String prompt;
}

final class LearnLessonClosed extends LearnEvent {
  const LearnLessonClosed();
}

final class LearnLessonMoveSubmitted extends LearnEvent {
  const LearnLessonMoveSubmitted(this.move);
  final ChessMoveInput move;
}

// --- State ---
class LearnState extends Equatable {
  const LearnState({
    this.loading = true,
    this.error,
    this.courses = const [],
    this.drills = const [],
    this.completedLessonIds = const {},
    this.activeLessonId,
    this.activeLessonTitle,
    this.activeLessonFen,
    this.activeLessonFeedback,
  });

  final bool loading;
  final String? error;
  final List<CourseEntity> courses;
  final List<PracticeDrillEntity> drills;
  final Set<String> completedLessonIds;
  final String? activeLessonId;
  final String? activeLessonTitle;
  final String? activeLessonFen;
  final String? activeLessonFeedback;

  bool get hasActiveLesson => activeLessonId != null && activeLessonFen != null;

  LearnState copyWith({
    bool? loading,
    String? error,
    bool clearError = false,
    List<CourseEntity>? courses,
    List<PracticeDrillEntity>? drills,
    Set<String>? completedLessonIds,
    String? activeLessonId,
    bool clearActiveLesson = false,
    String? activeLessonTitle,
    String? activeLessonFen,
    String? activeLessonFeedback,
  }) {
    return LearnState(
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      courses: courses ?? this.courses,
      drills: drills ?? this.drills,
      completedLessonIds: completedLessonIds ?? this.completedLessonIds,
      activeLessonId: clearActiveLesson ? null : (activeLessonId ?? this.activeLessonId),
      activeLessonTitle: clearActiveLesson ? null : (activeLessonTitle ?? this.activeLessonTitle),
      activeLessonFen: clearActiveLesson ? null : (activeLessonFen ?? this.activeLessonFen),
      activeLessonFeedback: clearActiveLesson ? null : (activeLessonFeedback ?? this.activeLessonFeedback),
    );
  }

  @override
  List<Object?> get props => [
        loading,
        error,
        courses,
        drills,
        completedLessonIds,
        activeLessonId,
        activeLessonTitle,
        activeLessonFen,
        activeLessonFeedback,
      ];
}

// --- BLoC ---
class LearnBloc extends Bloc<LearnEvent, LearnState> {
  LearnBloc({required ILearnRepository repository})
      : _loadOverview = LoadLearnOverviewUseCase(repository),
        _verifyMove = VerifyLessonMoveUseCase(repository),
        _completeLesson = CompleteLessonUseCase(repository),
        super(const LearnState()) {
    on<LearnOverviewRequested>(_onLoad);
    on<LearnLessonOpened>(_onOpenLesson);
    on<LearnLessonClosed>((_, emit) => emit(state.copyWith(clearActiveLesson: true)));
    on<LearnLessonMoveSubmitted>(_onLessonMove);
  }

  final LoadLearnOverviewUseCase _loadOverview;
  final VerifyLessonMoveUseCase _verifyMove;
  final CompleteLessonUseCase _completeLesson;

  Future<void> _onLoad(LearnOverviewRequested event, Emitter<LearnState> emit) async {
    emit(state.copyWith(loading: true, clearError: true));
    final res = await _loadOverview();
    switch (res) {
      case Success<LearnOverviewData>(value: final data):
        emit(state.copyWith(
          loading: false,
          courses: data.courses,
          drills: data.drills,
          completedLessonIds: data.completedLessonIds,
        ));
      case Err<LearnOverviewData>(failure: final f):
        emit(state.copyWith(loading: false, error: f.message));
    }
  }

  void _onOpenLesson(LearnLessonOpened event, Emitter<LearnState> emit) {
    emit(state.copyWith(
      activeLessonId: event.id,
      activeLessonTitle: event.title,
      activeLessonFen: event.fen,
      activeLessonFeedback: event.prompt,
    ));
  }

  Future<void> _onLessonMove(LearnLessonMoveSubmitted event, Emitter<LearnState> emit) async {
    final lessonId = state.activeLessonId;
    if (lessonId == null) return;
    final uci = '${event.move.from}${event.move.to}${event.move.promotion ?? ''}';

    final res = await _verifyMove(lessonId: lessonId, moveUci: uci);
    switch (res) {
      case Success<LessonVerifyResult>(value: final r):
        if (r.correct) {
          await _completeLesson(lessonId: lessonId);
          emit(state.copyWith(
            activeLessonFen: r.fenAfter.isNotEmpty ? r.fenAfter : state.activeLessonFen,
            completedLessonIds: {...state.completedLessonIds, lessonId},
            activeLessonFeedback: 'Correct (${r.playedSan})! Lesson completed (+100%).',
          ));
        } else {
          emit(state.copyWith(
            activeLessonFeedback: 'Not quite (${r.playedSan}). Try again!',
          ));
        }
      case Err<LessonVerifyResult>(failure: final f):
        emit(state.copyWith(activeLessonFeedback: f.message));
    }
  }
}

