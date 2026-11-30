import '../../../../core/error/failures.dart';
import '../entities/course_entity.dart';

abstract interface class ILearnRepository {
  Future<Result<LearnOverviewData>> loadOverview();
  Future<Result<LessonVerifyResult>> verifyLessonMove({
    required String lessonId,
    required String moveUci,
  });
  Future<Result<void>> completeLesson({
    required String lessonId,
    int score = 100,
  });
}

