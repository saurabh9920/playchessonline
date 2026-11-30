import 'package:equatable/equatable.dart';
import '../../../play/domain/entities/chess_game.dart';

class HomeDashboardData extends Equatable {
  const HomeDashboardData({
    this.dailyPuzzleTitle,
    this.recentGames = const [],
    this.subscriptionEnabled = false,
  });

  final String? dailyPuzzleTitle;
  final List<GameRecordEntity> recentGames;
  final bool subscriptionEnabled;

  @override
  List<Object?> get props => [dailyPuzzleTitle, recentGames, subscriptionEnabled];
}

