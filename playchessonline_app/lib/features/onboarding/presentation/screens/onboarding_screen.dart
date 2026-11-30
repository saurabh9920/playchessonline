import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/i_onboarding_repository.dart';
import '../../domain/usecases/complete_onboarding_usecase.dart';
import '../bloc/onboarding_bloc.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => OnboardingBloc(
        completeOnboarding: CompleteOnboardingUseCase(ctx.read<IOnboardingRepository>()),
      ),
      child: const _OnboardingView(),
    );
  }
}

class _OnboardingView extends StatefulWidget {
  const _OnboardingView();

  @override
  State<_OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<_OnboardingView> {
  String _experience = 'intermediate';
  final Set<String> _goals = {'Improve rating'};
  String _timeControl = '10+0';
  String _avatar = '♟️';

  static const _levels = [
    ('beginner', 'Beginner (600)', 'Just learning the rules & basic tactics'),
    ('casual', 'Casual (900)', 'Play for fun and know common openings'),
    ('intermediate', 'Intermediate (1200)', 'Spot forks/pins and play solid endgames'),
    ('advanced', 'Advanced (1550)', 'Competitive club player'),
    ('expert', 'Expert (1900)', 'Tournament-level preparation'),
  ];

  static const _goalOptions = [
    'Improve rating',
    'Learn chess',
    'Play competitively',
    'Practice tactics',
    'Study openings',
  ];

  static const _avatars = ['♟️', '♞', '♝', '♜', '♛', '♚', '🦁', '🦅'];
  static const _timeControls = ['1+0', '3+2', '5+0', '10+0', '15+10', 'daily-1d'];

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OnboardingBloc, OnboardingState>(
      listener: (context, state) {
        if (state is OnboardingCompleted) {
          context.read<AuthBloc>().add(AuthUserUpdated(state.user));
        } else if (state is OnboardingError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        final submitting = state is OnboardingSubmitting;
        return Scaffold(
          appBar: AppBar(title: const Text('Welcome! Personalize Your Chess')),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('1. Choose Avatar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _avatars.map((a) {
                        final selected = _avatar == a;
                        return ChoiceChip(
                          label: Text(a, style: const TextStyle(fontSize: 20)),
                          selected: selected,
                          selectedColor: ChessColors.green,
                          onSelected: (_) => setState(() => _avatar = a),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      '2. Experience Level (Calibrates Provisional Rating)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ..._levels.map((lvl) {
                      final selected = _experience == lvl.$1;
                      return Card(
                        color: selected ? ChessColors.green.withValues(alpha: 0.18) : ChessColors.panel,
                        child: ListTile(
                          title: Text(lvl.$2, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(lvl.$3, style: const TextStyle(fontSize: 12)),
                          trailing: selected ? const Icon(Icons.check_circle, color: ChessColors.green) : null,
                          onTap: () => setState(() => _experience = lvl.$1),
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                    const Text('3. Your Goals', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _goalOptions.map((g) {
                        final selected = _goals.contains(g);
                        return FilterChip(
                          label: Text(g),
                          selected: selected,
                          selectedColor: ChessColors.green,
                          labelStyle: TextStyle(color: selected ? Colors.black : Colors.white),
                          onSelected: (v) {
                            setState(() {
                              if (v) {
                                _goals.add(g);
                              } else if (_goals.length > 1) {
                                _goals.remove(g);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    const Text('4. Preferred Time Control', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _timeControls.map((tc) {
                        final selected = _timeControl == tc;
                        return ChoiceChip(
                          label: Text(tc),
                          selected: selected,
                          selectedColor: ChessColors.green,
                          labelStyle: TextStyle(color: selected ? Colors.black : Colors.white),
                          onSelected: (_) => setState(() => _timeControl = tc),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: submitting
                          ? null
                          : () => context.read<OnboardingBloc>().add(OnboardingSubmitted(
                                experienceLevel: _experience,
                                goals: _goals.toList(),
                                preferredTimeControl: _timeControl,
                                avatar: _avatar,
                              )),
                      child: Text(submitting ? 'Saving...' : 'Start Playing'),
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
}
