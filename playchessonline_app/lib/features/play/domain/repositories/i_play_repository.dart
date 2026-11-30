import '../../../../core/error/failures.dart';
import '../entities/chess_game.dart';

abstract interface class IPlayRepository {
  Future<Result<List<BotEntity>>> getBots();
  Future<Result<BotMoveResponse?>> requestBotMove({
    required String fen,
    required String botId,
  });
  Future<Result<void>> saveGame(Map<String, dynamic> payload);
  Future<Result<List<GameRecordEntity>>> getGames({String? userId});

  Stream<PlaySocketEvent> watchSocketEvents();
  void findMatch({required String timeControl, required bool rated, required String colorPreference});
  void cancelMatch();
  void createChallenge({required String timeControl, required bool rated, required String colorPreference});
  void joinChallenge(String code);
  void makeMove({
    required String gameId,
    required String from,
    required String to,
    required String promotion,
    required int expectedVersion,
  });
  void offerDraw(String gameId);
  void respondDraw(String gameId, bool accept);
  void claimDraw(String gameId);
  void resign(String gameId);
  void requestRematch(String gameId);
  void acceptRematch(String gameId);
  void sendChat(String gameId, String message);
}

