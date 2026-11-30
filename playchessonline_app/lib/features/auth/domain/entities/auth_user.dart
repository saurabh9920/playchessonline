import 'package:equatable/equatable.dart';

/// Pure Dart domain entity for an authenticated player.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.username,
    required this.email,
    required this.role,
    required this.country,
    required this.avatar,
    required this.rapidRating,
    required this.blitzRating,
    required this.bulletRating,
    required this.puzzleRating,
    this.classicalRating = 1200,
    this.bio = '',
    this.experienceLevel = 'beginner',
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.puzzlesSolved = 0,
    this.emailVerified = false,
    this.twoFactorEnabled = false,
    this.needsOnboarding = false,
  });

  final String id;
  final String username;
  final String email;
  final String role;
  final String country;
  final String avatar;
  final int rapidRating;
  final int blitzRating;
  final int bulletRating;
  final int classicalRating;
  final int puzzleRating;
  final String bio;
  final String experienceLevel;
  final int wins;
  final int losses;
  final int draws;
  final int puzzlesSolved;
  final bool emailVerified;
  final bool twoFactorEnabled;
  final bool needsOnboarding;

  @override
  List<Object?> get props => [
        id,
        username,
        email,
        role,
        country,
        avatar,
        rapidRating,
        blitzRating,
        bulletRating,
        classicalRating,
        puzzleRating,
        bio,
        experienceLevel,
        wins,
        losses,
        draws,
        puzzlesSolved,
        emailVerified,
        twoFactorEnabled,
        needsOnboarding,
      ];
}
