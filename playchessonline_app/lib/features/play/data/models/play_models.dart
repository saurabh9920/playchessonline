import '../../domain/entities/chess_game.dart';

class PlayModels {
  const PlayModels._();

  static BotEntity botFromJson(Map<String, dynamic> json) => BotEntity(
        id: json['id'] as String,
        name: json['name'] as String,
        rating: (json['rating'] as num).toInt(),
        avatar: (json['avatar'] ?? '🤖') as String,
        tagline: (json['tagline'] ?? '') as String,
        personality: (json['personality'] ?? 'casual') as String,
      );

  static GameRecordEntity gameFromJson(Map<String, dynamic> json) => GameRecordEntity(
        id: json['id'] as String,
        whiteUsername: (json['whiteUsername'] ?? 'White') as String,
        whiteRating: ((json['whiteRating'] ?? 1200) as num).toInt(),
        blackUsername: (json['blackUsername'] ?? 'Black') as String,
        blackRating: ((json['blackRating'] ?? 1200) as num).toInt(),
        timeControl: (json['timeControl'] ?? '10+0') as String,
        result: (json['result'] ?? '*') as String,
        termination: (json['termination'] ?? '') as String,
        pgn: (json['pgn'] ?? '') as String,
        fen: (json['fen'] ?? '') as String,
        createdAt: (json['createdAt'] ?? '') as String,
        openingName: json['openingName'] as String?,
        openingEco: json['openingEco'] as String?,
      );
}

