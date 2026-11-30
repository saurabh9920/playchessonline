import 'package:flutter/material.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../analysis/presentation/screens/analysis_screen.dart';
import '../../../insights/presentation/screens/insights_screen.dart';
import '../../../learn/presentation/learn_screen.dart';
import '../../../play/presentation/screens/play_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../puzzles/presentation/screens/puzzles_screen.dart';
import '../../../social/presentation/community_screen.dart';
import 'home_dashboard_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  BoardThemePreset _boardTheme = BoardThemePreset.presets.first;
  String? _analysisPgn;

  void _openAnalysis(String pgn) {
    setState(() {
      _analysisPgn = pgn;
      _index = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeDashboardScreen(
        onNavigateTab: (i) => setState(() => _index = i),
        onAnalyzePgn: _openAnalysis,
      ),
      PlayScreen(boardTheme: _boardTheme, onAnalyzePgn: _openAnalysis),
      PuzzlesScreen(boardTheme: _boardTheme),
      AnalysisScreen(boardTheme: _boardTheme, initialPgn: _analysisPgn),
      LearnScreen(boardTheme: _boardTheme),
      const CommunityScreen(),
      const InsightsScreen(),
      ProfileScreen(
        boardTheme: _boardTheme,
        onChangeTheme: (theme) => setState(() => _boardTheme = theme),
        onAnalyzePgn: _openAnalysis,
      ),
    ];

    final isWide = MediaQuery.of(context).size.width >= 780;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Text('♚ ', style: TextStyle(fontSize: 22, color: ChessColors.green)),
            Text('PlayChessOnline', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: ChessColors.card,
                  selectedIndex: _index,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: NavigationRailLabelType.all,
                  selectedIconTheme: const IconThemeData(color: ChessColors.green),
                  selectedLabelTextStyle: const TextStyle(color: ChessColors.green, fontWeight: FontWeight.bold),
                  destinations: const [
                    NavigationRailDestination(icon: Icon(Icons.home), label: Text('Home')),
                    NavigationRailDestination(icon: Icon(Icons.sports_esports), label: Text('Play')),
                    NavigationRailDestination(icon: Icon(Icons.extension), label: Text('Puzzles')),
                    NavigationRailDestination(icon: Icon(Icons.analytics), label: Text('Analysis')),
                    NavigationRailDestination(icon: Icon(Icons.school), label: Text('Learn')),
                    NavigationRailDestination(icon: Icon(Icons.groups), label: Text('Community')),
                    NavigationRailDestination(icon: Icon(Icons.insights), label: Text('Insights')),
                    NavigationRailDestination(icon: Icon(Icons.person), label: Text('Profile')),
                  ],
                ),
                Expanded(child: pages[_index]),
              ],
            )
          : pages[_index],
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              backgroundColor: ChessColors.card,
              indicatorColor: ChessColors.green.withValues(alpha: 0.2),
              selectedIndex: _index >= 4 ? 4 : _index,
              onDestinationSelected: (i) {
                if (i < 4) {
                  setState(() => _index = i);
                } else {
                  showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: ChessColors.panel,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.school, color: ChessColors.green),
                            title: const Text('Learn & Drills'),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _index = 4);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.groups, color: ChessColors.green),
                            title: const Text('Community & Tournaments'),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _index = 5);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.insights, color: ChessColors.green),
                            title: const Text('Insights'),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _index = 6);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.person, color: ChessColors.green),
                            title: const Text('Profile & Settings'),
                            onTap: () {
                              Navigator.pop(ctx);
                              setState(() => _index = 7);
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }
              },
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
                NavigationDestination(icon: Icon(Icons.sports_esports), label: 'Play'),
                NavigationDestination(icon: Icon(Icons.extension), label: 'Puzzles'),
                NavigationDestination(icon: Icon(Icons.analytics), label: 'Analysis'),
                NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
              ],
            ),
    );
  }
}
