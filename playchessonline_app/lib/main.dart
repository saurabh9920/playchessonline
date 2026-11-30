import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/network/api_service.dart';
import 'core/network/socket_service.dart';
import 'core/theme/chess_theme.dart';
import 'features/analysis/data/repositories/analysis_repository_impl.dart';
import 'features/analysis/domain/repositories/i_analysis_repository.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/i_auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/screens/auth_screen.dart';
import 'features/home/data/repositories/home_repository_impl.dart';
import 'features/home/domain/repositories/i_home_repository.dart';
import 'features/home/presentation/screens/home_shell.dart';
import 'features/insights/data/repositories/insights_repository_impl.dart';
import 'features/insights/domain/repositories/i_insights_repository.dart';
import 'features/learn/data/repositories/learn_repository_impl.dart';
import 'features/learn/domain/repositories/i_learn_repository.dart';
import 'features/onboarding/data/repositories/onboarding_repository_impl.dart';
import 'features/onboarding/domain/repositories/i_onboarding_repository.dart';
import 'features/onboarding/presentation/screens/onboarding_screen.dart';
import 'features/play/data/repositories/play_repository_impl.dart';
import 'features/play/domain/repositories/i_play_repository.dart';
import 'features/profile/data/repositories/profile_repository_impl.dart';
import 'features/profile/domain/repositories/i_profile_repository.dart';
import 'features/puzzles/data/repositories/puzzle_repository_impl.dart';
import 'features/puzzles/domain/repositories/i_puzzle_repository.dart';
import 'features/social/data/repositories/social_repository_impl.dart';
import 'features/social/domain/repositories/i_social_repository.dart';
import 'features/subscription/data/repositories/subscription_repository_impl.dart';
import 'features/subscription/domain/repositories/i_subscription_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final apiService = ApiService();
  final socketService = SocketService();

  runApp(
    PlayChessOnlineRoot(
      apiService: apiService,
      socketService: socketService,
    ),
  );
}

class PlayChessOnlineRoot extends StatelessWidget {
  const PlayChessOnlineRoot({
    super.key,
    required this.apiService,
    required this.socketService,
    this.restoreSessionOnStart = true,
  });

  final ApiService apiService;
  final SocketService socketService;
  final bool restoreSessionOnStart;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<IAuthRepository>(
          create: (_) => AuthRepositoryImpl(api: apiService, socket: socketService),
        ),
        RepositoryProvider<IOnboardingRepository>(
          create: (_) => OnboardingRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<IHomeRepository>(
          create: (_) => HomeRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<IPlayRepository>(
          create: (_) => PlayRepositoryImpl(api: apiService, socket: socketService),
        ),
        RepositoryProvider<IAnalysisRepository>(
          create: (_) => AnalysisRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<IPuzzleRepository>(
          create: (_) => PuzzleRepositoryImpl(api: apiService, socket: socketService),
        ),
        RepositoryProvider<ILearnRepository>(
          create: (_) => LearnRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<ISocialRepository>(
          create: (_) => SocialRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<IInsightsRepository>(
          create: (_) => InsightsRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<IProfileRepository>(
          create: (_) => ProfileRepositoryImpl(api: apiService),
        ),
        RepositoryProvider<ISubscriptionRepository>(
          create: (_) => SubscriptionRepositoryImpl(api: apiService),
        ),
      ],
      child: BlocProvider(
        create: (ctx) {
          final bloc = AuthBloc(repository: ctx.read<IAuthRepository>());
          if (restoreSessionOnStart) {
            bloc.add(const AuthRestoreRequested());
          }
          return bloc;
        },
        child: const PlayChessOnlineApp(),
      ),
    );
  }
}

class PlayChessOnlineApp extends StatelessWidget {
  const PlayChessOnlineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, authState) {
        Widget home = const AuthScreen();
        if (authState.isAuthenticated) {
          home = authState.user!.needsOnboarding
              ? const OnboardingScreen()
              : const HomeShell();
        }

        return MaterialApp(
          title: 'PlayChessOnline',
          debugShowCheckedModeBanner: false,
          theme: buildChessTheme(),
          home: home,
        );
      },
    );
  }
}
