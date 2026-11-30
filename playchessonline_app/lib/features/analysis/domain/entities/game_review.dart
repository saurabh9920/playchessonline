import 'package:equatable/equatable.dart';

/// Pure Dart domain entities for Stockfish + AI Game Review.
enum MoveClassification {
  brilliant,
  great,
  best,
  excellent,
  good,
  inaccuracy,
  mistake,
  missedWin,
  blunder,
}

class AnalyzedMoveEntity extends Equatable {
  const AnalyzedMoveEntity({
    required this.ply,
    required this.moveNumber,
    required this.color,
    required this.san,
    required this.uci,
    required this.fen,
    required this.evalBeforeCp,
    required this.evalAfterCp,
    required this.bestMoveSan,
    required this.classification,
    this.fenBefore = '',
    this.bestMoveUci = '',
    this.cpLoss = 0,
    this.principalVariation = const [],
  });

  final int ply;
  final int moveNumber;
  final String color;
  final String san;
  final String uci;
  final String fen;
  final int evalBeforeCp;
  final int evalAfterCp;
  final String bestMoveSan;
  final String classification;
  final String fenBefore;
  final String bestMoveUci;
  final int cpLoss;
  final List<String> principalVariation;

  @override
  List<Object?> get props => [ply, san, uci, fen, evalBeforeCp, evalAfterCp, classification];
}

class GameReviewEntity extends Equatable {
  const GameReviewEntity({
    required this.whiteAccuracy,
    required this.blackAccuracy,
    required this.moves,
    this.openingName,
    this.openingEco,
  });

  final double whiteAccuracy;
  final double blackAccuracy;
  final List<AnalyzedMoveEntity> moves;
  final String? openingName;
  final String? openingEco;

  @override
  List<Object?> get props => [whiteAccuracy, blackAccuracy, moves, openingName, openingEco];
}

class MistakeRetryResult extends Equatable {
  const MistakeRetryResult({
    required this.correct,
    required this.playedSan,
  });

  final bool correct;
  final String playedSan;

  @override
  List<Object?> get props => [correct, playedSan];
}

class OpeningContinuationEntity extends Equatable {
  const OpeningContinuationEntity({
    required this.san,
    required this.games,
  });

  final String san;
  final int games;

  @override
  List<Object?> get props => [san, games];
}

class OpeningExplorerEntity extends Equatable {
  const OpeningExplorerEntity({
    required this.totalGames,
    this.continuations = const [],
  });

  final int totalGames;
  final List<OpeningContinuationEntity> continuations;

  @override
  List<Object?> get props => [totalGames, continuations];
}

class SavedStudyEntity extends Equatable {
  const SavedStudyEntity({
    required this.id,
    required this.title,
    required this.fen,
    this.pgn = '',
  });

  final String id;
  final String title;
  final String fen;
  final String pgn;

  @override
  List<Object?> get props => [id, title, fen, pgn];
}
