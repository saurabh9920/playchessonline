import 'package:equatable/equatable.dart';

class LessonEntity extends Equatable {
  const LessonEntity({
    required this.id,
    required this.title,
    required this.sequenceNumber,
    required this.fen,
    required this.prompt,
    required this.solutionUci,
  });

  final String id;
  final String title;
  final int sequenceNumber;
  final String fen;
  final String prompt;
  final String solutionUci;

  @override
  List<Object?> get props => [id, title, sequenceNumber, fen, prompt, solutionUci];
}

class CourseEntity extends Equatable {
  const CourseEntity({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.difficulty,
    this.lessons = const [],
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String difficulty;
  final List<LessonEntity> lessons;

  @override
  List<Object?> get props => [id, title, description, category, difficulty, lessons];
}

class PracticeDrillEntity extends Equatable {
  const PracticeDrillEntity({
    required this.id,
    required this.title,
    required this.category,
    required this.difficulty,
    required this.fen,
    required this.goal,
  });

  final String id;
  final String title;
  final String category;
  final String difficulty;
  final String fen;
  final String goal;

  @override
  List<Object?> get props => [id, title, category, difficulty, fen, goal];
}

class LessonVerifyResult extends Equatable {
  const LessonVerifyResult({
    required this.correct,
    required this.playedSan,
    required this.fenAfter,
  });

  final bool correct;
  final String playedSan;
  final String fenAfter;

  @override
  List<Object?> get props => [correct, playedSan, fenAfter];
}

class LearnOverviewData extends Equatable {
  const LearnOverviewData({
    this.courses = const [],
    this.drills = const [],
    this.completedLessonIds = const {},
  });

  final List<CourseEntity> courses;
  final List<PracticeDrillEntity> drills;
  final Set<String> completedLessonIds;

  @override
  List<Object?> get props => [courses, drills, completedLessonIds];
}
