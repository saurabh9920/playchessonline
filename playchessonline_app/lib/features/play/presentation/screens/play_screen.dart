import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../../core/widgets/interactive_chess_board.dart';
import '../../../../core/widgets/player_banner.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/i_play_repository.dart';
import '../bloc/play_bloc.dart';

class PlayScreen extends StatelessWidget {
  const PlayScreen({
    super.key,
    required this.boardTheme,
    required this.onAnalyzePgn,
  });

  final BoardThemePreset boardTheme;
  final void Function(String pgn) onAnalyzePgn;

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.id;
    return BlocProvider(
      create: (ctx) => PlayBloc(repository: ctx.read<IPlayRepository>())
        ..add(PlayInitialized(currentUserId: userId)),
      child: _PlayView(boardTheme: boardTheme, onAnalyzePgn: onAnalyzePgn),
    );
  }
}

class _PlayView extends StatefulWidget {
  const _PlayView({required this.boardTheme, required this.onAnalyzePgn});

  final BoardThemePreset boardTheme;
  final void Function(String pgn) onAnalyzePgn;

  @override
  State<_PlayView> createState() => _PlayViewState();
}

class _PlayViewState extends State<_PlayView> {
  final _joinCodeCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();

  static const _timeControls = [
    ('1+0', 'Bullet 1 min'),
    ('3+0', 'Blitz 3 min'),
    ('3+2', 'Blitz 3+2'),
    ('5+0', 'Blitz 5 min'),
    ('10+0', 'Rapid 10 min'),
    ('15+10', 'Rapid 15+10'),
    ('daily-1d', 'Daily 1 day'),
  ];

  @override
  void dispose() {
    _joinCodeCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlayBloc, PlayState>(
      listenWhen: (prev, curr) =>
          (curr.toastMessage != null && curr.toastMessage != prev.toastMessage) ||
          (curr.pendingIncomingDrawOffer && !prev.pendingIncomingDrawOffer) ||
          (curr.gameOver && !prev.gameOver),
      listener: (context, state) {
        if (state.toastMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.toastMessage!)),
          );
        }
        if (state.gameOver) {
          context.read<AuthBloc>().add(const AuthProfileRefreshed());
        }
        if (state.pendingIncomingDrawOffer) {
          final bloc = context.read<PlayBloc>();
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: ChessColors.panel,
              title: const Text('Draw Offered'),
              content: const Text('Your opponent offered a draw. Accept?'),
              actions: [
                TextButton(
                  onPressed: () {
                    bloc.add(const PlayDrawResponded(false));
                    Navigator.pop(ctx);
                  },
                  child: const Text('Decline'),
                ),
                ElevatedButton(
                  onPressed: () {
                    bloc.add(const PlayDrawResponded(true));
                    Navigator.pop(ctx);
                  },
                  child: const Text('Accept Draw'),
                ),
              ],
            ),
          );
        }
      },
      builder: (context, state) {
        if (state.mode == PlayMode.lobby) {
          return _buildLobby(context, state);
        }
        return _buildActiveGame(context, state);
      },
    );
  }

  Widget _buildLobby(BuildContext context, PlayState state) {
    final bloc = context.read<PlayBloc>();
    final user = context.watch<AuthBloc>().state.user;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: ChessColors.panel,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: ChessColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚡ Play Online', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _timeControls.map((tc) {
                        final selected = state.selectedTimeControl == tc.$1;
                        return ChoiceChip(
                          label: Text(tc.$2),
                          selected: selected,
                          selectedColor: ChessColors.green,
                          labelStyle: TextStyle(
                            color: selected ? Colors.black : Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => bloc.add(PlayTimeControlChanged(tc.$1)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilterChip(
                          label: Text(state.rated ? 'Rated' : 'Casual (Unrated)'),
                          selected: state.rated,
                          selectedColor: ChessColors.green,
                          labelStyle: TextStyle(color: state.rated ? Colors.black : Colors.white),
                          onSelected: (v) => bloc.add(PlayRatedToggled(v)),
                        ),
                        DropdownButton<String>(
                          value: state.colorPreference,
                          dropdownColor: ChessColors.card,
                          items: const [
                            DropdownMenuItem(value: 'random', child: Text('Color: Random')),
                            DropdownMenuItem(value: 'white', child: Text('Play White')),
                            DropdownMenuItem(value: 'black', child: Text('Play Black')),
                          ],
                          onChanged: (v) {
                            if (v != null) bloc.add(PlayColorPreferenceChanged(v));
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => bloc.add(
                            state.inQueue ? const PlayCancelMatchRequested() : const PlayFindMatchRequested(),
                          ),
                          icon: Icon(state.inQueue ? Icons.close : Icons.play_arrow),
                          label: Text(state.inQueue
                              ? 'Searching (${state.selectedTimeControl})... Cancel'
                              : 'Find Match (${state.selectedTimeControl})'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => bloc.add(const PlayCreateChallengeRequested()),
                          icon: const Icon(Icons.link),
                          label: const Text('Challenge Friend'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => bloc.add(const PlayLocalGameStarted()),
                          icon: const Icon(Icons.people),
                          label: const Text('Pass & Play'),
                        ),
                      ],
                    ),
                    if (state.challengeCode != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ChessColors.card,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Share Challenge Code: ${state.challengeCode} (waiting for friend...)',
                          style: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        SizedBox(
                          width: 200,
                          child: TextField(
                            controller: _joinCodeCtrl,
                            decoration: const InputDecoration(hintText: 'Enter Friend Code', isDense: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: () => bloc.add(PlayJoinChallengeRequested(_joinCodeCtrl.text.trim())),
                          child: const Text('Join'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('🤖 Play vs Bots', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: state.bots.map((bot) {
                  return SizedBox(
                    width: 290,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: ChessColors.panel,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ChessColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(bot.avatar, style: const TextStyle(fontSize: 28)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(bot.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    Text('Elo ${bot.rating}', style: const TextStyle(color: ChessColors.green, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(bot.tagline, style: const TextStyle(color: ChessColors.textMuted, fontSize: 12)),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => bloc.add(PlayBotGameStarted(
                                bot: bot,
                                playerName: user?.username ?? 'You',
                                playerRating: user?.rapidRating ?? 1200,
                              )),
                              child: const Text('Play'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveGame(BuildContext context, PlayState state) {
    final bloc = context.read<PlayBloc>();
    final topIsBlack = !state.flipped;

    final topBanner = PlayerBanner(
      username: topIsBlack ? state.blackName : state.whiteName,
      rating: topIsBlack ? state.blackRating : state.whiteRating,
      avatar: topIsBlack ? (state.activeBot?.avatar ?? '♚') : '♔',
      timeMs: state.mode == PlayMode.online ? (topIsBlack ? state.blackTimeMs : state.whiteTimeMs) : null,
      isActiveTurn: topIsBlack ? !state.isWhiteTurn : state.isWhiteTurn,
    );

    final bottomBanner = PlayerBanner(
      username: topIsBlack ? state.whiteName : state.blackName,
      rating: topIsBlack ? state.whiteRating : state.blackRating,
      avatar: topIsBlack ? '♔' : (state.activeBot?.avatar ?? '♚'),
      timeMs: state.mode == PlayMode.online ? (topIsBlack ? state.whiteTimeMs : state.blackTimeMs) : null,
      isActiveTurn: topIsBlack ? state.isWhiteTurn : !state.isWhiteTurn,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        final boardSection = ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            children: [
              if (state.opponentDisconnected)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ChessColors.warning.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Opponent disconnected — 30s grace period before auto-forfeit',
                    style: TextStyle(color: ChessColors.warning, fontSize: 12),
                  ),
                ),
              topBanner,
              const SizedBox(height: 8),
              InteractiveChessBoard(
                fen: state.fen,
                onMove: (mv) => bloc.add(PlayBoardMoveMade(mv)),
                flipped: state.flipped,
                interactive: !state.gameOver,
                allowedColor: state.mode == PlayMode.local ? null : state.playerColor,
                lastFrom: state.lastFrom,
                lastTo: state.lastTo,
                premoveFrom: state.premove?.from,
                premoveTo: state.premove?.to,
                theme: widget.boardTheme,
              ),
              const SizedBox(height: 8),
              bottomBanner,
            ],
          ),
        );

        final sidePanel = Container(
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
                  Expanded(
                    child: Text(
                      state.gameOver
                          ? 'Game Over: ${state.resultText}'
                          : (state.isWhiteTurn ? 'White to move' : 'Black to move'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.swap_vert),
                    tooltip: 'Flip Board',
                    onPressed: () => bloc.add(const PlayBoardFlipped()),
                  ),
                ],
              ),
              if (state.openingLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(state.openingLabel!, style: const TextStyle(color: ChessColors.green, fontSize: 12)),
                ),
              const Divider(color: ChessColors.border),
              SizedBox(
                height: 150,
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: List.generate(state.moveHistory.length, (i) {
                      final prefix = i % 2 == 0 ? '${(i ~/ 2) + 1}. ' : '';
                      return Text('$prefix${state.moveHistory[i]}', style: const TextStyle(fontFamily: 'monospace'));
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (state.mode == PlayMode.online && !state.gameOver) ...[
                    OutlinedButton(
                      onPressed: () => bloc.add(const PlayDrawOffered()),
                      child: const Text('Offer Draw'),
                    ),
                    OutlinedButton(
                      onPressed: () => bloc.add(const PlayDrawClaimed()),
                      child: const Text('Claim Draw'),
                    ),
                    OutlinedButton(
                      onPressed: () => bloc.add(const PlayResigned()),
                      style: OutlinedButton.styleFrom(foregroundColor: ChessColors.danger),
                      child: const Text('Resign'),
                    ),
                  ],
                  if (state.gameOver) ...[
                    ElevatedButton.icon(
                      onPressed: () => widget.onAnalyzePgn(state.pgn),
                      icon: const Icon(Icons.analytics),
                      label: const Text('Game Review'),
                    ),
                    if (state.mode == PlayMode.online)
                      OutlinedButton.icon(
                        onPressed: () => bloc.add(const PlayRematchAction()),
                        icon: const Icon(Icons.replay),
                        label: Text(state.rematchOffered ? 'Accept Rematch' : 'Rematch'),
                      ),
                  ],
                  TextButton(
                    onPressed: () => bloc.add(const PlayReturnedToLobby()),
                    child: const Text('Back to Lobby'),
                  ),
                ],
              ),
              if (state.mode == PlayMode.online) ...[
                const Divider(color: ChessColors.border),
                const Text('Live Chat', style: TextStyle(fontSize: 12, color: ChessColors.textMuted)),
                const SizedBox(height: 6),
                SizedBox(
                  height: 90,
                  child: ListView.builder(
                    itemCount: state.chat.length,
                    itemBuilder: (_, idx) => Text(
                      '${state.chat[idx]['sender']}: ${state.chat[idx]['message']}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatCtrl,
                        decoration: const InputDecoration(hintText: 'Say gg...', isDense: true),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send, color: ChessColors.green),
                      onPressed: () {
                        bloc.add(PlayChatSent(_chatCtrl.text));
                        _chatCtrl.clear();
                      },
                    ),
                  ],
                ),
              ],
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
                    boardSection,
                    const SizedBox(width: 24),
                    SizedBox(width: 340, child: sidePanel),
                  ],
                )
              : Column(
                  children: [
                    boardSection,
                    const SizedBox(height: 16),
                    sidePanel,
                  ],
                ),
        );
      },
    );
  }
}
