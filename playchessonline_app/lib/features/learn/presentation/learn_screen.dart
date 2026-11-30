import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/chess_theme.dart';
import '../../../core/widgets/interactive_chess_board.dart';
import '../domain/repositories/i_learn_repository.dart';
import 'bloc/learn_bloc.dart';

class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key, this.boardTheme});

  final BoardThemePreset? boardTheme;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => LearnBloc(repository: ctx.read<ILearnRepository>())
        ..add(const LearnOverviewRequested()),
      child: _LearnView(boardTheme: boardTheme),
    );
  }
}

class _LearnView extends StatelessWidget {
  const _LearnView({this.boardTheme});
  final BoardThemePreset? boardTheme;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LearnBloc, LearnState>(
      builder: (context, state) {
        final bloc = context.read<LearnBloc>();

        if (state.loading) {
          return const Center(child: CircularProgressIndicator(color: ChessColors.green));
        }
        if (state.error != null) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(state.error!, style: const TextStyle(color: Colors.redAccent)),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => bloc.add(const LearnOverviewRequested()),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }

        if (state.hasActiveLesson) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () => bloc.add(const LearnLessonClosed()),
                        ),
                        Expanded(
                          child: Text(
                            state.activeLessonTitle ?? 'Interactive Lesson',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InteractiveChessBoard(
                      fen: state.activeLessonFen!,
                      onMove: (mv) => bloc.add(LearnLessonMoveSubmitted(mv)),
                      theme: boardTheme ?? BoardThemePreset.presets.first,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ChessColors.panel,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: ChessColors.border),
                      ),
                      child: Text(
                        state.activeLessonFeedback ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => bloc.add(const LearnOverviewRequested()),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Interactive Courses', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...state.courses.map((course) => Card(
                    color: ChessColors.card,
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.school, color: ChessColors.green),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  course.title,
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ),
                              Chip(label: Text(course.difficulty), visualDensity: VisualDensity.compact),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(course.description, style: const TextStyle(color: ChessColors.textMuted, fontSize: 13)),
                          if (course.lessons.isNotEmpty) ...[
                            const Divider(height: 20, color: ChessColors.border),
                            ...course.lessons.map((lesson) {
                              final done = state.completedLessonIds.contains(lesson.id);
                              return ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  done ? Icons.check_circle : Icons.play_circle_outline,
                                  color: ChessColors.green,
                                ),
                                title: Text(lesson.title),
                                subtitle: Text(
                                  lesson.prompt,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: ElevatedButton(
                                  onPressed: () => bloc.add(LearnLessonOpened(
                                    id: lesson.id,
                                    title: lesson.title,
                                    fen: lesson.fen,
                                    prompt: lesson.prompt,
                                  )),
                                  child: Text(done ? 'Replay' : 'Start'),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 12),
              const Text('Endgame & Checkmate Drills', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...state.drills.map((d) => Card(
                    color: ChessColors.card,
                    child: ListTile(
                      leading: const Icon(Icons.fitness_center, color: ChessColors.green),
                      title: Text(d.title),
                      subtitle: Text('${d.category} • ${d.goal}'),
                      trailing: OutlinedButton(
                        onPressed: () => bloc.add(LearnLessonOpened(
                          id: d.id,
                          title: d.title,
                          fen: d.fen,
                          prompt: d.goal,
                        )),
                        child: const Text('Practice'),
                      ),
                    ),
                  )),
            ],
          ),
        );
      },
    );
  }
}
