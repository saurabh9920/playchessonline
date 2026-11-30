import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../domain/repositories/i_insights_repository.dart';
import '../../domain/usecases/get_insights_usecase.dart';
import '../bloc/insights_bloc.dart';

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => InsightsBloc(
        getInsights: GetMyInsightsUseCase(ctx.read<IInsightsRepository>()),
      )..add(const InsightsRequested()),
      child: const _InsightsView(),
    );
  }
}

class _InsightsView extends StatelessWidget {
  const _InsightsView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InsightsBloc, InsightsState>(
      builder: (context, state) {
        if (state is InsightsLoading) {
          return const Center(child: CircularProgressIndicator(color: ChessColors.green));
        }
        if (state is InsightsError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(state.message, style: const TextStyle(color: ChessColors.danger)),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => context.read<InsightsBloc>().add(const InsightsRequested()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        final ins = (state as InsightsLoaded).insights;
        return RefreshIndicator(
          onRefresh: () async => context.read<InsightsBloc>().add(const InsightsRequested()),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: ChessColors.panel,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Performance Overview', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('Total Games: ${ins.totalGames} • Overall Win Rate: ${ins.winRate}%'),
                      const SizedBox(height: 8),
                      Text('White: ${ins.whiteWins}W / ${ins.whiteDraws}D / ${ins.whiteLosses}L'),
                      Text('Black: ${ins.blackWins}W / ${ins.blackDraws}D / ${ins.blackLosses}L'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: ChessColors.panel,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Opening Analytics', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      if (ins.openings.isEmpty)
                        const Text('Play games to unlock opening analytics.', style: TextStyle(color: ChessColors.textMuted))
                      else
                        ...ins.openings.map((o) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${o.eco} ${o.opening}'),
                              trailing: Text('${o.games} games (${o.wins}W / ${o.draws}D / ${o.losses}L)'),
                            )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: ChessColors.panel,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tactical Weakness Breakdown', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('Puzzle Accuracy: ${ins.puzzleAccuracy}% (${ins.puzzleCorrect}/${ins.puzzleAttempts})'),
                      ...ins.byTheme.map((t) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(t.theme),
                            trailing: Text('${t.accuracy}% (${t.correct}/${t.attempts})'),
                          )),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
