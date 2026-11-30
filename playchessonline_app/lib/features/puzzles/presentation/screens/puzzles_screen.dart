import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/i_puzzle_repository.dart';
import '../bloc/puzzles_bloc.dart';

class PuzzlesScreen extends StatelessWidget {
  const PuzzlesScreen({super.key, required this.boardTheme});

  final BoardThemePreset boardTheme;

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthBloc>().state.user;
    return BlocProvider(
      create: (ctx) => PuzzlesBloc(repository: ctx.read<IPuzzleRepository>())
        ..add(PuzzlesInitialized(
          currentUserId: user?.id,
          puzzleRating: user?.puzzleRating ?? 1200,
        )),
      child: _PuzzlesView(boardTheme: boardTheme),
    );
  }
}

class _PuzzlesView extends StatelessWidget {
  const _PuzzlesView({required this.boardTheme});
  final BoardThemePreset boardTheme;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthBloc>().state.user;

    return BlocConsumer<PuzzlesBloc, PuzzlesState>(
      listenWhen: (prev, curr) => curr.profileNeedsRefresh && !prev.profileNeedsRefresh,
      listener: (context, _) {
        context.read<AuthBloc>().add(const AuthProfileRefreshed());
      },
      builder: (context, state) {
        final bloc = context.read<PuzzlesBloc>();

        final modeBar = Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Rated / Daily'),
                selected: state.mode == PuzzleMode.standard,
                selectedColor: ChessColors.green,
                labelStyle: TextStyle(color: state.mode == PuzzleMode.standard ? Colors.black : Colors.white),
                onSelected: (_) => bloc.add(const PuzzleDailyRequested()),
              ),
              ChoiceChip(
                label: const Text('Puzzle Rush 3m'),
                selected: state.mode == PuzzleMode.rush,
                selectedColor: ChessColors.green,
                labelStyle: TextStyle(color: state.mode == PuzzleMode.rush ? Colors.black : Colors.white),
                onSelected: (_) => bloc.add(const PuzzleRushStarted(rushMode: '3min')),
              ),
              ChoiceChip(
                label: Text(state.battleSearching ? 'Searching Battle...' : 'Puzzle Battle 1v1'),
                selected: state.mode == PuzzleMode.battle || state.battleSearching,
                selectedColor: ChessColors.green,
                labelStyle: TextStyle(
                  color: (state.mode == PuzzleMode.battle || state.battleSearching)
                      ? Colors.black
                      : Colors.white,
                ),
                onSelected: (_) => bloc.add(const PuzzleBattleToggled()),
              ),
              ChoiceChip(
                label: const Text('History'),
                selected: state.mode == PuzzleMode.history,
                selectedColor: ChessColors.green,
                labelStyle: TextStyle(color: state.mode == PuzzleMode.history ? Colors.black : Colors.white),
                onSelected: (_) => bloc.add(const PuzzleHistoryRequested()),
              ),
            ],
          ),
        );

        if (state.mode == PuzzleMode.history) {
          final h = state.history;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    modeBar,
                    Card(
                      color: ChessColors.panel,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Attempts: ${h?.total ?? 0} • Solved: ${h?.solved ?? 0} • Accuracy: ${h?.accuracy ?? 0}%',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...(h?.attempts ?? const []).map((a) => ListTile(
                          leading: Icon(
                            a.isCorrect ? Icons.check_circle : Icons.cancel,
                            color: a.isCorrect ? ChessColors.green : ChessColors.danger,
                          ),
                          title: Text(a.title),
                          subtitle: Text('${a.theme} • Rating ${a.puzzleRating}'),
                        )),
                  ],
                ),
              ),
            ),
          );
        }

        if (state.loading || state.puzzle == null) {
          return Column(
            children: [
              Padding(padding: const EdgeInsets.all(16), child: modeBar),
              const Expanded(child: Center(child: CircularProgressIndicator(color: ChessColors.green))),
            ],
          );
        }

        final puzzle = state.puzzle!;
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 860;
            final board = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: InteractiveChessBoard(
                fen: state.boardFen,
                onMove: (mv) => bloc.add(PuzzleMovePlayed(mv)),
                interactive: !state.solved && !state.failed,
                lastFrom: state.lastFrom,
                lastTo: state.lastTo,
                theme: boardTheme,
              ),
            );

            final panel = Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ChessColors.panel,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ChessColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.mode == PuzzleMode.rush)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Score: ${state.rushScore}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: ChessColors.green),
                          ),
                          Text('Strikes: ${state.rushMistakes} / 3', style: const TextStyle(color: ChessColors.danger)),
                          Text('${state.rushSecondsLeft ~/ 60}:${(state.rushSecondsLeft % 60).toString().padLeft(2, '0')}'),
                        ],
                      ),
                    ),
                  if (state.mode == PuzzleMode.battle) ...[
                    ...state.battlePlayers.map((p) => Text('${p['username']}: ${p['score']} pts (${p['mistakes']} X)')),
                    if (state.battleResult != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(state.battleResult!, style: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.bold)),
                      ),
                    const Divider(color: ChessColors.border),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        puzzle.isDaily ? 'Daily Puzzle' : 'Rated Puzzle',
                        style: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Puzzle Elo: ${user?.puzzleRating ?? 1200} • 🔥 ${state.streak}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (state.mode == PuzzleMode.standard && state.themes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DropdownButton<String?>(
                      value: state.selectedTheme,
                      isExpanded: true,
                      dropdownColor: ChessColors.card,
                      hint: const Text('Filter by Theme (All)'),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All Themes')),
                        ...state.themes.map((t) => DropdownMenuItem<String?>(
                              value: t.theme,
                              child: Text('${t.theme} (${t.count})'),
                            )),
                      ],
                      onChanged: (v) => bloc.add(PuzzleThemeSelected(
                        theme: v,
                        rating: user?.puzzleRating ?? 1200,
                      )),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(puzzle.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(puzzle.description, style: const TextStyle(color: ChessColors.textMuted)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: state.solved
                          ? ChessColors.green.withValues(alpha: 0.2)
                          : state.failed
                              ? ChessColors.danger.withValues(alpha: 0.2)
                              : ChessColors.card,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.status,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: state.solved
                            ? ChessColors.green
                            : state.failed
                                ? ChessColors.danger
                                : Colors.white,
                      ),
                    ),
                  ),
                  if (state.mode == PuzzleMode.standard) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => bloc.add(PuzzleNextRequested(rating: user?.puzzleRating ?? 1200)),
                          icon: const Icon(Icons.skip_next),
                          label: const Text('Next Puzzle'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => bloc.add(const PuzzleRetried()),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => bloc.add(const PuzzleHintRequested()),
                          icon: const Icon(Icons.lightbulb_outline),
                          label: const Text('Hint'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  modeBar,
                  isWide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            board,
                            const SizedBox(width: 24),
                            SizedBox(width: 360, child: panel),
                          ],
                        )
                      : Column(
                          children: [
                            board,
                            const SizedBox(height: 16),
                            panel,
                          ],
                        ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
