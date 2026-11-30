import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/i_home_repository.dart';
import '../../domain/usecases/load_home_dashboard_usecase.dart';
import '../bloc/home_bloc.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({
    super.key,
    required this.onNavigateTab,
    required this.onAnalyzePgn,
  });

  final void Function(int tabIndex) onNavigateTab;
  final void Function(String pgn) onAnalyzePgn;

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.id;
    return BlocProvider(
      create: (ctx) => HomeBloc(
        loadDashboard: LoadHomeDashboardUseCase(ctx.read<IHomeRepository>()),
      )..add(HomeDashboardRequested(userId: userId)),
      child: _HomeDashboardView(
        onNavigateTab: onNavigateTab,
        onAnalyzePgn: onAnalyzePgn,
      ),
    );
  }
}

class _HomeDashboardView extends StatelessWidget {
  const _HomeDashboardView({
    required this.onNavigateTab,
    required this.onAnalyzePgn,
  });

  final void Function(int tabIndex) onNavigateTab;
  final void Function(String pgn) onAnalyzePgn;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthBloc>().state.user;
    if (user == null) return const SizedBox.shrink();

    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, state) {
        final data = state is HomeLoaded ? state.data : null;

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HomeBloc>().add(HomeDashboardRequested(userId: user.id));
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                      child: Row(
                        children: [
                          Text(user.avatar, style: const TextStyle(fontSize: 40)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back, ${user.username}',
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Rapid ${user.rapidRating} • Blitz ${user.blitzRating} • Puzzle ${user.puzzleRating}',
                                  style: const TextStyle(color: ChessColors.textMuted, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          Chip(
                            label: Text(
                              (data?.subscriptionEnabled ?? false)
                                  ? 'Membership Active'
                                  : 'All Features Unlocked',
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor: ChessColors.card,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _actionCard(
                          icon: Icons.flash_on,
                          title: 'Quick Play',
                          subtitle: 'Online matchmaking & friend codes',
                          onTap: () => onNavigateTab(1),
                        ),
                        _actionCard(
                          icon: Icons.extension,
                          title: 'Puzzles & Rush',
                          subtitle: data?.dailyPuzzleTitle != null
                              ? 'Daily: ${data!.dailyPuzzleTitle}'
                              : 'Solve tactical puzzles',
                          onTap: () => onNavigateTab(2),
                        ),
                        _actionCard(
                          icon: Icons.analytics,
                          title: 'Stockfish Review',
                          subtitle: 'Analyze games & AI Chess Coach',
                          onTap: () => onNavigateTab(3),
                        ),
                        _actionCard(
                          icon: Icons.school,
                          title: 'Courses & Drills',
                          subtitle: 'Interactive lessons & endgames',
                          onTap: () => onNavigateTab(4),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Recent Games', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                              TextButton(
                                onPressed: () => onNavigateTab(6),
                                child: const Text('View Insights'),
                              ),
                            ],
                          ),
                          if (state is HomeLoading)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator(color: ChessColors.green)),
                            )
                          else if (data == null || data.recentGames.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text('No games played yet. Jump into Quick Play!', style: TextStyle(color: ChessColors.textMuted)),
                            )
                          else
                            ...data.recentGames.map((g) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('${g.whiteUsername} vs ${g.blackUsername}'),
                                  subtitle: Text('${g.timeControl} • ${g.result} (${g.termination})'),
                                  trailing: TextButton(
                                    onPressed: g.pgn.isNotEmpty ? () => onAnalyzePgn(g.pgn) : null,
                                    child: const Text('Review', style: TextStyle(color: ChessColors.green)),
                                  ),
                                )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 228,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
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
              Icon(icon, color: ChessColors.green, size: 28),
              const SizedBox(height: 10),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: ChessColors.textMuted, fontSize: 12), maxLines: 2),
            ],
          ),
        ),
      ),
    );
  }
}
