import 'package:equatable/equatable.dart';

class OpeningStatEntity extends Equatable {
  const OpeningStatEntity({
    required this.eco,
    required this.opening,
    required this.games,
    required this.wins,
    required this.draws,
    required this.losses,
  });
  final String eco;
  final String opening;
  final int games;
  final int wins;
  final int draws;
  final int losses;

  @override
  List<Object?> get props => [eco, opening, games, wins, draws, losses];
}

class TacticalThemeStatEntity extends Equatable {
  const TacticalThemeStatEntity({
    required this.theme,
    required this.attempts,
    required this.correct,
    required this.accuracy,
  });
  final String theme;
  final int attempts;
  final int correct;
  final num accuracy;

  @override
  List<Object?> get props => [theme, attempts, correct, accuracy];
}

class InsightsEntity extends Equatable {
  const InsightsEntity({
    required this.totalGames,
    required this.winRate,
    required this.whiteWins,
    required this.whiteDraws,
    required this.whiteLosses,
    required this.blackWins,
    required this.blackDraws,
    required this.blackLosses,
    required this.puzzleAccuracy,
    required this.puzzleCorrect,
    required this.puzzleAttempts,
    this.openings = const [],
    this.byTheme = const [],
  });

  final int totalGames;
  final num winRate;
  final int whiteWins;
  final int whiteDraws;
  final int whiteLosses;
  final int blackWins;
  final int blackDraws;
  final int blackLosses;
  final num puzzleAccuracy;
  final int puzzleCorrect;
  final int puzzleAttempts;
  final List<OpeningStatEntity> openings;
  final List<TacticalThemeStatEntity> byTheme;

  @override
  List<Object?> get props => [totalGames, winRate, puzzleAccuracy, openings, byTheme];
}

