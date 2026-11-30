import '../../../../core/error/failures.dart';
import '../entities/course_entity.dart';
import '../repositories/i_learn_repository.dart';

class LoadLearnOverviewUseCase {
  const LoadLearnOverviewUseCase(this._repository);
  final ILearnRepository _repository;
  Future<Result<LearnOverviewData>> call() => _repository.loadOverview();
}

class VerifyLessonMoveUseCase {
  const VerifyLessonMoveUseCase(this._repository);
  final ILearnRepository _repository;
  Future<Result<LessonVerifyResult>> call({
    required String lessonId,
    required String moveUci,
  }) =>
      _repository.verifyLessonMove(lessonId: lessonId, moveUci: moveUci);
}

class CompleteLessonUseCase {
  const CompleteLessonUseCase(this._repository);
  final ILearnRepository _repository;
  Future<Result<void>> call({required String lessonId, int score = 100}) =>
      _repository.completeLesson(lessonId: lessonId, score: score);
}

