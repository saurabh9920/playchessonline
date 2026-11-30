import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../domain/repositories/i_analysis_repository.dart';
import '../../domain/usecases/analysis_usecases.dart';
import '../bloc/coach_bloc.dart';

/// REVIEW-04: Grounded AI Coach explanation & follow-up Q&A panel backed by CoachBloc.
class AiCoachPanel extends StatelessWidget {
  const AiCoachPanel({
    super.key,
    required this.fen,
    this.playedMove,
    this.bestMove,
    this.evalBeforeCp = 0,
    this.evalAfterCp = 0,
    this.principalVariation = const [],
  });

  final String fen;
  final String? playedMove;
  final String? bestMove;
  final int evalBeforeCp;
  final int evalAfterCp;
  final List<String> principalVariation;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => CoachBloc(
        askCoach: AskCoachUseCase(ctx.read<IAnalysisRepository>()),
      ),
      child: _AiCoachView(
        fen: fen,
        playedMove: playedMove,
        bestMove: bestMove,
        evalBeforeCp: evalBeforeCp,
        evalAfterCp: evalAfterCp,
        principalVariation: principalVariation,
      ),
    );
  }
}

class _AiCoachView extends StatefulWidget {
  const _AiCoachView({
    required this.fen,
    this.playedMove,
    this.bestMove,
    required this.evalBeforeCp,
    required this.evalAfterCp,
    required this.principalVariation,
  });

  final String fen;
  final String? playedMove;
  final String? bestMove;
  final int evalBeforeCp;
  final int evalAfterCp;
  final List<String> principalVariation;

  @override
  State<_AiCoachView> createState() => _AiCoachViewState();
}

class _AiCoachViewState extends State<_AiCoachView> {
  final _questionCtrl = TextEditingController();

  @override
  void dispose() {
    _questionCtrl.dispose();
    super.dispose();
  }

  void _ask(BuildContext context, {String? question}) {
    context.read<CoachBloc>().add(CoachAsked(
          fen: widget.fen,
          playedMove: widget.playedMove,
          bestMove: widget.bestMove,
          evalBeforeCp: widget.evalBeforeCp,
          evalAfterCp: widget.evalAfterCp,
          principalVariation: widget.principalVariation,
          question: question,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CoachBloc, CoachState>(
      builder: (context, state) {
        final exp = state.explanation;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ChessColors.panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('AI Chess Coach', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ElevatedButton.icon(
                    onPressed: state.loading ? null : () => _ask(context),
                    icon: const Icon(Icons.psychology, size: 16),
                    label: Text(state.loading ? 'Thinking...' : 'Ask Coach'),
                  ),
                ],
              ),
              if (state.error != null) ...[
                const SizedBox(height: 8),
                Text(state.error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
              ],
              if (exp != null) ...[
                const SizedBox(height: 10),
                Text(
                  '${exp.classification} • ${exp.concept}',
                  style: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.w600, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Text(exp.explanation, style: const TextStyle(fontSize: 13)),
                if (exp.validatedPv.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Engine Line: ${exp.validatedPv.join(' ')}',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white70),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _questionCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Ask a follow-up question...',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: state.loading ? null : () => _ask(context, question: _questionCtrl.text),
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
