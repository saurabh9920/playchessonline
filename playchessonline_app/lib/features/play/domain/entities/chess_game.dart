import 'package:equatable/equatable.dart';

class BotEntity extends Equatable {
  const BotEntity({
    required this.id,
    required this.name,
    required this.rating,
    required this.avatar,
    required this.tagline,
    required this.personality,
  });

  final String id;
  final String name;
  final int rating;
  final String avatar;
  final String tagline;
  final String personality;

  @override
  List<Object?> get props => [id, name, rating, avatar, tagline, personality];
}

class GameRecordEntity extends Equatable {
  const GameRecordEntity({
    required this.id,
    required this.whiteUsername,
    required this.whiteRating,
    required this.blackUsername,
    required this.blackRating,
    required this.timeControl,
    required this.result,
    required this.termination,
    required this.pgn,
    required this.fen,
    required this.createdAt,
    this.openingName,
    this.openingEco,
  });

  final String id;
  final String whiteUsername;
  final int whiteRating;
  final String blackUsername;
  final int blackRating;
  final String timeControl;
  final String result;
  final String termination;
  final String pgn;
  final String fen;
  final String createdAt;
  final String? openingName;
  final String? openingEco;

  @override
  List<Object?> get props => [id, whiteUsername, blackUsername, timeControl, result, pgn];
}

class BotMoveResponse extends Equatable {
  const BotMoveResponse({
    required this.from,
    required this.to,
    this.promotion,
  });

  final String from;
  final String to;
  final String? promotion;

  @override
  List<Object?> get props => [from, to, promotion];
}

/// Real-time multiplayer events emitted from the play socket stream.
sealed class PlaySocketEvent {
  const PlaySocketEvent();
}

final class QueueJoinedSocketEvent extends PlaySocketEvent {
  const QueueJoinedSocketEvent();
}

final class QueueCancelledSocketEvent extends PlaySocketEvent {
  const QueueCancelledSocketEvent();
}

final class ChallengeCreatedSocketEvent extends PlaySocketEvent {
  const ChallengeCreatedSocketEvent(this.code);
  final String? code;
}

final class MatchFoundSocketEvent extends PlaySocketEvent {
  const MatchFoundSocketEvent({
    required this.gameId,
    required this.yourColor,
    required this.whiteName,
    required this.whiteRating,
    required this.whiteTimeMs,
    required this.blackName,
    required this.blackRating,
    required this.blackTimeMs,
  });

  final String gameId;
  final String yourColor;
  final String whiteName;
  final int whiteRating;
  final int whiteTimeMs;
  final String blackName;
  final int blackRating;
  final int blackTimeMs;
}

final class MoveMadeSocketEvent extends PlaySocketEvent {
  const MoveMadeSocketEvent({
    required this.gameId,
    required this.fen,
    required this.from,
    required this.to,
    required this.san,
    required this.whiteTimeMs,
    required this.blackTimeMs,
  });

  final String gameId;
  final String fen;
  final String? from;
  final String? to;
  final String san;
  final int? whiteTimeMs;
  final int? blackTimeMs;
}

final class MoveRejectedSocketEvent extends PlaySocketEvent {
  const MoveRejectedSocketEvent(this.error);
  final String error;
}

final class ClockSyncSocketEvent extends PlaySocketEvent {
  const ClockSyncSocketEvent({
    required this.gameId,
    required this.whiteTimeMs,
    required this.blackTimeMs,
  });
  final String gameId;
  final int? whiteTimeMs;
  final int? blackTimeMs;
}

final class OpponentDisconnectedSocketEvent extends PlaySocketEvent {
  const OpponentDisconnectedSocketEvent(this.gameId);
  final String gameId;
}

final class DrawOfferedSocketEvent extends PlaySocketEvent {
  const DrawOfferedSocketEvent({required this.gameId, required this.byColor});
  final String gameId;
  final String byColor;
}

final class RematchOfferedSocketEvent extends PlaySocketEvent {
  const RematchOfferedSocketEvent({required this.gameId, required this.byUserId});
  final String gameId;
  final String? byUserId;
}

final class ChatMessageSocketEvent extends PlaySocketEvent {
  const ChatMessageSocketEvent({
    required this.gameId,
    required this.sender,
    required this.message,
  });
  final String gameId;
  final String sender;
  final String message;
}

final class GameOverSocketEvent extends PlaySocketEvent {
  const GameOverSocketEvent({
    required this.gameId,
    required this.result,
    required this.termination,
    this.openingLabel,
  });
  final String gameId;
  final String result;
  final String termination;
  final String? openingLabel;
}
