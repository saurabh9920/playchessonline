import '../../../../core/error/failures.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/entities/course_entity.dart';
import '../../domain/repositories/i_learn_repository.dart';

class LearnRepositoryImpl implements ILearnRepository {
  const LearnRepositoryImpl({required ApiService api}) : _api = api;
  final ApiService _api;

  @override
  Future<Result<LearnOverviewData>> loadOverview() async {
    try {
      final coursesRes = await _api.get('/api/learn/courses');
      final drillsRes = await _api.get('/api/learn/practice');
      final progRes = await _api.get('/api/learn/progress').catchError((_) => <String, dynamic>{});

      final courses = (coursesRes['courses'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        final lessons = (m['lessons'] as List<dynamic>? ?? []).map((l) {
          final lm = l as Map<String, dynamic>;
          return LessonEntity(
            id: (lm['id'] ?? '') as String,
            title: (lm['title'] ?? '') as String,
            sequenceNumber: ((lm['sequenceNumber'] ?? 1) as num).toInt(),
            fen: (lm['fen'] ?? '') as String,
            prompt: (lm['prompt'] ?? '') as String,
            solutionUci: (lm['solutionUci'] ?? '') as String,
          );
        }).toList();
        return CourseEntity(
          id: (m['id'] ?? '') as String,
          title: (m['title'] ?? '') as String,
          description: (m['description'] ?? '') as String,
          category: (m['category'] ?? 'tactics') as String,
          difficulty: (m['difficulty'] ?? 'beginner') as String,
          lessons: lessons,
        );
      }).toList();

      final drills = (drillsRes['drills'] as List<dynamic>? ?? []).map((e) {
        final m = e as Map<String, dynamic>;
        return PracticeDrillEntity(
          id: (m['id'] ?? '') as String,
          title: (m['title'] ?? '') as String,
          category: (m['category'] ?? 'endgame') as String,
          difficulty: (m['difficulty'] ?? 'beginner') as String,
          fen: (m['fen'] ?? '') as String,
          goal: (m['goal'] ?? '') as String,
        );
      }).toList();

      final completed = ((progRes['progress'] as List<dynamic>?) ?? [])
          .map((e) => ((e as Map)['lesson_id'] ?? e['lessonId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();

      return Success(LearnOverviewData(
        courses: courses,
        drills: drills,
        completedLessonIds: completed,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<LessonVerifyResult>> verifyLessonMove({
    required String lessonId,
    required String moveUci,
  }) async {
    try {
      final res = await _api.post('/api/learn/lessons/$lessonId/verify', {'move': moveUci});
      return Success(LessonVerifyResult(
        correct: res['correct'] == true,
        playedSan: (res['playedSan'] ?? moveUci).toString(),
        fenAfter: (res['fenAfter'] ?? '') as String,
      ));
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }

  @override
  Future<Result<void>> completeLesson({
    required String lessonId,
    int score = 100,
  }) async {
    try {
      await _api.post('/api/learn/lessons/$lessonId/complete', {'score': score});
      return const Success(null);
    } catch (e) {
      return Err(ServerFailure(e.toString().replaceFirst('Exception: ', '')));
    }
  }
}

