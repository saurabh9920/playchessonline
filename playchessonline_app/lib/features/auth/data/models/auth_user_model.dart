import '../../domain/entities/auth_user.dart';

/// Data transfer model mapping `/api/auth/*` and `/api/users/*` JSON to [AuthUser].
class AuthUserModel {
  const AuthUserModel._();

  static AuthUser fromJson(Map<String, dynamic> json) {
    final ratings = (json['ratings'] as Map<String, dynamic>?) ?? const {};
    final stats = (json['stats'] as Map<String, dynamic>?) ?? const {};
    final onboarding = (json['onboarding'] as Map<String, dynamic>?) ?? const {};
    final role = (json['role'] ?? 'player') as String;

    return AuthUser(
      id: (json['id'] ?? '') as String,
      username: (json['username'] ?? 'Player') as String,
      email: (json['email'] ?? '') as String,
      role: role,
      country: (json['country'] ?? 'US') as String,
      avatar: (json['avatar'] ?? '♟️') as String,
      rapidRating: ((ratings['rapid'] ?? 1200) as num).toInt(),
      blitzRating: ((ratings['blitz'] ?? 1200) as num).toInt(),
      bulletRating: ((ratings['bullet'] ?? 1200) as num).toInt(),
      classicalRating: ((ratings['classical'] ?? 1200) as num).toInt(),
      puzzleRating: ((ratings['puzzle'] ?? 1200) as num).toInt(),
      bio: (json['bio'] ?? '') as String,
      experienceLevel: (json['experienceLevel'] ?? 'beginner') as String,
      wins: ((stats['wins'] ?? 0) as num).toInt(),
      losses: ((stats['losses'] ?? 0) as num).toInt(),
      draws: ((stats['draws'] ?? 0) as num).toInt(),
      puzzlesSolved: ((stats['puzzlesSolved'] ?? 0) as num).toInt(),
      emailVerified: (json['emailVerified'] ?? false) as bool,
      twoFactorEnabled: (json['twoFactorEnabled'] ?? false) as bool,
      needsOnboarding: role != 'guest' && onboarding['completedAt'] == null,
    );
  }
}

