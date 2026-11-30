import '../../../../core/error/failures.dart';
import '../entities/chess_game.dart';
import '../repositories/i_play_repository.dart';

class GetBotsUseCase {
  const GetBotsUseCase(this._repository);
  final IPlayRepository _repository;
  Future<Result<List<BotEntity>>> call() => _repository.getBots();
}

class RequestBotMoveUseCase {
  const RequestBotMoveUseCase(this._repository);
  final IPlayRepository _repository;
  Future<Result<BotMoveResponse?>> call({required String fen, required String botId}) =>
      _repository.requestBotMove(fen: fen, botId: botId);
}

class SaveGameUseCase {
  const SaveGameUseCase(this._repository);
  final IPlayRepository _repository;
  Future<Result<void>> call(Map<String, dynamic> payload) => _repository.saveGame(payload);
}

class GetGamesUseCase {
  const GetGamesUseCase(this._repository);
  final IPlayRepository _repository;
  Future<Result<List<GameRecordEntity>>> call({String? userId}) =>
      _repository.getGames(userId: userId);
}

