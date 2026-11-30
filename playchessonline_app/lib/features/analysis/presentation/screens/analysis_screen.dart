import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../../core/widgets/eval_bar.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../domain/repositories/i_analysis_repository.dart';
import '../bloc/analysis_bloc.dart';
import '../widgets/ai_coach_panel.dart';

class AnalysisScreen extends StatelessWidget {
  const AnalysisScreen({
    super.key,
    required this.boardTheme,
    this.initialPgn,
  });

  final BoardThemePreset boardTheme;
  final String? initialPgn;

  static const _defaultPgn =
      '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. c3 Nf6 5. d4 exd4 6. cxd4 Bb4+';

  @override
  Widget build(BuildContext context) {
    final pgn = (initialPgn != null && initialPgn!.isNotEmpty) ? initialPgn! : _defaultPgn;
    return BlocProvider(
      create: (ctx) => AnalysisBloc(repository: ctx.read<IAnalysisRepository>())
        ..add(AnalysisRunRequested(pgn: pgn))
        ..add(const AnalysisSavedStudiesLoaded()),
      child: _AnalysisView(boardTheme: boardTheme, initialPgn: pgn),
    );
  }
}

class _AnalysisView extends StatefulWidget {
  const _AnalysisView({required this.boardTheme, required this.initialPgn});

  final BoardThemePreset boardTheme;
  final String initialPgn;

  @override
  State<_AnalysisView> createState() => _AnalysisViewState();
}

class _AnalysisViewState extends State<_AnalysisView> {
  late final TextEditingController _pgnCtrl;
  final _fenCtrl = TextEditingController();
  final _studyTitleCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pgnCtrl = TextEditingController(text: widget.initialPgn);
  }

  @override
  void didUpdateWidget(covariant _AnalysisView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPgn != oldWidget.initialPgn && widget.initialPgn.isNotEmpty) {
      _pgnCtrl.text = widget.initialPgn;
      context.read<AnalysisBloc>().add(AnalysisRunRequested(pgn: widget.initialPgn));
    }
  }

  @override
  void dispose() {
    _pgnCtrl.dispose();
    _fenCtrl.dispose();
    _studyTitleCtrl.dispose();
    super.dispose();
  }

  Color _badgeColor(String classification) {
    switch (classification) {
      case 'Brilliant':
        return Colors.cyanAccent;
      case 'Great':
        return Colors.lightBlueAccent;
      case 'Best':
        return ChessColors.green;
      case 'Excellent':
        return const Color(0xFF96BC4B);
      case 'Good':
        return const Color(0xFF7FA650);
      case 'Inaccuracy':
        return ChessColors.warning;
      case 'Mistake':
        return Colors.orange;
      case 'Missed Win':
      case 'Blunder':
        return ChessColors.danger;
      default:
        return ChessColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AnalysisBloc, AnalysisState>(
      listener: (context, state) {
        if (_fenCtrl.text != state.boardFen) {
          _fenCtrl.text = state.boardFen;
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.errorMessage!)));
        }
        if (state.infoMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.infoMessage!)));
        }
      },
      builder: (context, state) {
        final bloc = context.read<AnalysisBloc>();
        final review = state.review;
        final currentMove = state.currentMove;
        final canRetry = currentMove != null &&
            currentMove.fenBefore.isNotEmpty &&
            ['Inaccuracy', 'Mistake', 'Blunder', 'Missed Win'].contains(currentMove.classification);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth > 900;

            final boardRow = Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: isWide ? 480 : 320,
                  child: EvalBar(
                    evalCp: currentMove?.evalAfterCp ?? 0,
                    flipped: state.flipped,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: InteractiveChessBoard(
                      fen: state.boardFen,
                      flipped: state.flipped,
                      interactive: state.mistakeRetryMode,
                      onMove: (mv) => bloc.add(AnalysisMistakeRetryMoveSubmitted(mv)),
                      lastFrom: !state.mistakeRetryMode && currentMove != null ? currentMove.uci.substring(0, 2) : null,
                      lastTo: !state.mistakeRetryMode && currentMove != null ? currentMove.uci.substring(2, 4) : null,
                      theme: widget.boardTheme,
                    ),
                  ),
                ),
              ],
            );

            final panel = Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ChessColors.panel,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ChessColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '📊 Game Review & Stockfish',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.swap_vert),
                        onPressed: () => bloc.add(const AnalysisBoardFlipped()),
                      ),
                    ],
                  ),
                  if (review?.openingName != null)
                    Text(
                      '${review!.openingEco ?? ''} ${review.openingName!}',
                      style: const TextStyle(color: ChessColors.green, fontSize: 12),
                    ),
                  if (review != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                const Text('White Accuracy', style: TextStyle(color: Colors.black54, fontSize: 11)),
                                Text(
                                  '${review.whiteAccuracy}%',
                                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 18),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: ChessColors.card,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              children: [
                                const Text('Black Accuracy', style: TextStyle(color: ChessColors.textMuted, fontSize: 11)),
                                Text(
                                  '${review.blackAccuracy}%',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (currentMove != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ChessColors.card,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _badgeColor(currentMove.classification)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${currentMove.moveNumber}. ${currentMove.san} — ${currentMove.classification}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _badgeColor(currentMove.classification),
                                ),
                              ),
                              Text(
                                'Best: ${currentMove.bestMoveSan}',
                                style: const TextStyle(fontSize: 12, color: ChessColors.textMuted),
                              ),
                            ],
                          ),
                          if (canRetry) ...[
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              onPressed: () => bloc.add(const AnalysisMistakeRetryToggled()),
                              icon: const Icon(Icons.replay_circle_filled, size: 16),
                              label: Text(state.mistakeRetryMode ? 'Exit Retry' : 'Retry Mistake'),
                            ),
                          ],
                          if (state.retryFeedback != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                state.retryFeedback!,
                                style: const TextStyle(fontSize: 12, color: ChessColors.green),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(onPressed: () => bloc.add(const AnalysisPlyStepped(-1)), icon: const Icon(Icons.first_page)),
                      IconButton(onPressed: () => bloc.add(AnalysisPlyStepped(state.plyIndex - 1)), icon: const Icon(Icons.chevron_left)),
                      IconButton(onPressed: () => bloc.add(AnalysisPlyStepped(state.plyIndex + 1)), icon: const Icon(Icons.chevron_right)),
                      IconButton(
                        onPressed: () => bloc.add(AnalysisPlyStepped((review?.moves.length ?? 1) - 1)),
                        icon: const Icon(Icons.last_page),
                      ),
                    ],
                  ),
                  if (review != null)
                    SizedBox(
                      height: 130,
                      child: ListView.builder(
                        itemCount: review.moves.length,
                        itemBuilder: (_, idx) {
                          final m = review.moves[idx];
                          final selected = idx == state.plyIndex;
                          return ListTile(
                            dense: true,
                            selected: selected,
                            selectedTileColor: ChessColors.green.withValues(alpha: 0.15),
                            onTap: () => bloc.add(AnalysisPlyStepped(idx)),
                            title: Text(
                              '${m.moveNumber}${m.color == 'white' ? '.' : '...'} ${m.san}',
                              style: const TextStyle(fontFamily: 'monospace'),
                            ),
                            trailing: Text(
                              m.classification,
                              style: TextStyle(color: _badgeColor(m.classification), fontSize: 12),
                            ),
                          );
                        },
                      ),
                    ),
                  if (state.openingExplorer != null) ...[
                    const Divider(color: ChessColors.border),
                    Text(
                      'Opening Explorer (${state.openingExplorer!.totalGames} games)',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: state.openingExplorer!.continuations
                          .take(5)
                          .map((c) => Chip(
                                label: Text('${c.san} (${c.games})', style: const TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                              ))
                          .toList(),
                    ),
                  ],
                  const Divider(color: ChessColors.border),
                  TextField(
                    controller: _pgnCtrl,
                    maxLines: 2,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(labelText: 'PGN Import / Export'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: state.analyzing
                              ? null
                              : () => bloc.add(AnalysisRunRequested(pgn: _pgnCtrl.text)),
                          child: Text(state.analyzing ? 'Analyzing...' : 'Analyze PGN'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: state.boardFen));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('FEN copied to clipboard')),
                          );
                        },
                        child: const Text('Copy FEN'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _fenCtrl,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                          decoration: const InputDecoration(labelText: 'Custom FEN Position', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => bloc.add(AnalysisCustomFenLoaded(_fenCtrl.text)),
                        child: const Text('Load FEN'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _studyTitleCtrl,
                          decoration: const InputDecoration(labelText: 'Study Title', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          bloc.add(AnalysisStudySaved(
                            title: _studyTitleCtrl.text,
                            pgn: _pgnCtrl.text,
                          ));
                          _studyTitleCtrl.clear();
                        },
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                  if (state.savedStudies.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: state.savedStudies.take(3).map((s) {
                        return ActionChip(
                          label: Text(s.title, style: const TextStyle(fontSize: 11)),
                          onPressed: () {
                            if (s.pgn.isNotEmpty) {
                              _pgnCtrl.text = s.pgn;
                              bloc.add(AnalysisRunRequested(pgn: s.pgn));
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  AiCoachPanel(
                    key: ValueKey('${state.boardFen}_${state.plyIndex}'),
                    fen: currentMove?.fenBefore.isNotEmpty == true ? currentMove!.fenBefore : state.boardFen,
                    playedMove: currentMove?.san,
                    bestMove: currentMove?.bestMoveSan,
                    evalBeforeCp: currentMove?.evalBeforeCp ?? 0,
                    evalAfterCp: currentMove?.evalAfterCp ?? 0,
                    principalVariation: currentMove?.principalVariation ?? const [],
                  ),
                ],
              ),
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(width: 520, child: boardRow),
                        const SizedBox(width: 24),
                        SizedBox(width: 400, child: panel),
                      ],
                    )
                  : Column(
                      children: [
                        SizedBox(height: 340, child: boardRow),
                        const SizedBox(height: 16),
                        panel,
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}
