import 'package:equatable/equatable.dart';

/// Pure Dart domain entity for a tactical puzzle.
class PuzzleEntity extends Equatable {
  const PuzzleEntity({
    required this.id,
    required this.title,
    required this.theme,
    required this.rating,
    required this.fen,
    required this.moves,
    this.description = '',
    this.isDaily = false,
  });

  final String id;
  final String title;
  final String theme;
  final int rating;
  final String fen;
  final List<String> moves;
  final String description;
  final bool isDaily;

  @override
  List<Object?> get props => [id, title, theme, rating, fen, moves, isDaily];
}

class PuzzleThemeEntity extends Equatable {
  const PuzzleThemeEntity({required this.theme, required this.count});
  final String theme;
  final int count;

  @override
  List<Object?> get props => [theme, count];
}

class PuzzleAttemptRecordEntity extends Equatable {
  const PuzzleAttemptRecordEntity({
    required this.title,
    required this.theme,
    required this.puzzleRating,
    required this.isCorrect,
  });

  final String title;
  final String theme;
  final String puzzleRating;
  final bool isCorrect;

  @override
  List<Object?> get props => [title, theme, puzzleRating, isCorrect];
}

class PuzzleHistoryEntity extends Equatable {
  const PuzzleHistoryEntity({
    required this.total,
    required this.solved,
    required this.accuracy,
    this.attempts = const [],
  });

  final int total;
  final int solved;
  final num accuracy;
  final List<PuzzleAttemptRecordEntity> attempts;

  @override
  List<Object?> get props => [total, solved, accuracy, attempts];
}

sealed class PuzzleBattleSocketEvent {
  const PuzzleBattleSocketEvent();
}

final class PuzzleBattleQueuedEvent extends PuzzleBattleSocketEvent {
  const PuzzleBattleQueuedEvent();
}

final class PuzzleBattleCancelledEvent extends PuzzleBattleSocketEvent {
  const PuzzleBattleCancelledEvent();
}

final class PuzzleBattleStartedEvent extends PuzzleBattleSocketEvent {
  const PuzzleBattleStartedEvent({
    required this.battleId,
    required this.puzzles,
    required this.players,
  });
  final String battleId;
  final List<PuzzleEntity> puzzles;
  final List<Map<String, dynamic>> players;
}

final class PuzzleBattleScoreEvent extends PuzzleBattleSocketEvent {
  const PuzzleBattleScoreEvent({required this.battleId, required this.players});
  final String battleId;
  final List<Map<String, dynamic>> players;
}

final class PuzzleBattleFinishedEvent extends PuzzleBattleSocketEvent {
  const PuzzleBattleFinishedEvent({required this.battleId, this.winnerId});
  final String battleId;
  final String? winnerId;
}
