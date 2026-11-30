import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/chess_theme.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../subscription/presentation/screens/subscription_screen.dart';
import '../../domain/repositories/i_profile_repository.dart';
import '../bloc/profile_bloc.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.boardTheme,
    required this.onChangeTheme,
    required this.onAnalyzePgn,
  });

  final BoardThemePreset boardTheme;
  final void Function(BoardThemePreset theme) onChangeTheme;
  final void Function(String pgn) onAnalyzePgn;

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.id;
    return BlocProvider(
      create: (ctx) => ProfileBloc(repository: ctx.read<IProfileRepository>())
        ..add(ProfileLoaded(userId: userId)),
      child: _ProfileView(
        boardTheme: boardTheme,
        onChangeTheme: onChangeTheme,
        onAnalyzePgn: onAnalyzePgn,
      ),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView({
    required this.boardTheme,
    required this.onChangeTheme,
    required this.onAnalyzePgn,
  });

  final BoardThemePreset boardTheme;
  final void Function(BoardThemePreset theme) onChangeTheme;
  final void Function(String pgn) onAnalyzePgn;

  Future<void> _showEditProfileDialog(BuildContext context, AuthUser user) async {
    final bloc = context.read<ProfileBloc>();
    final bioCtrl = TextEditingController(text: user.bio);
    final avatarCtrl = TextEditingController(text: user.avatar);
    final countryCtrl = TextEditingController(text: user.country);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChessColors.panel,
        title: const Text('Edit Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: avatarCtrl, decoration: const InputDecoration(labelText: 'Avatar Emoji')),
            const SizedBox(height: 8),
            TextField(controller: countryCtrl, decoration: const InputDecoration(labelText: 'Country Code')),
            const SizedBox(height: 8),
            TextField(controller: bioCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              bloc.add(ProfileUpdated(
                avatar: avatarCtrl.text.trim(),
                country: countryCtrl.text.trim(),
                bio: bioCtrl.text.trim(),
              ));
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSecurityDialog(BuildContext context, AuthUser user) async {
    final bloc = context.read<ProfileBloc>();
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    var twoFactor = user.twoFactorEnabled;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: ChessColors.panel,
          title: const Text('Security & Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('Two-Factor Auth'),
                value: twoFactor,
                onChanged: (v) {
                  setModalState(() => twoFactor = v);
                  bloc.add(ProfileTwoFactorToggled(v));
                },
              ),
              const Divider(color: ChessColors.border),
              TextField(controller: curCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Current Password')),
              const SizedBox(height: 8),
              TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'New Password')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ElevatedButton(
              onPressed: () {
                bloc.add(ProfilePasswordChanged(
                  currentPassword: curCtrl.text,
                  newPassword: newCtrl.text,
                ));
                Navigator.pop(ctx);
              },
              child: const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showNotificationsDialog(BuildContext context, ProfileState state) async {
    final bloc = context.read<ProfileBloc>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChessColors.panel,
        title: const Text('Notifications'),
        content: SizedBox(
          width: 360,
          child: state.notifications.isEmpty
              ? const Text('No notifications yet.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: state.notifications
                      .take(10)
                      .map((n) => ListTile(dense: true, title: Text(n.title), subtitle: Text(n.type)))
                      .toList(),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              bloc.add(const ProfileNotificationsCleared());
              Navigator.pop(ctx);
            },
            child: const Text('Mark All Read'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthBloc>().state.user;
    if (user == null) return const SizedBox.shrink();

    return BlocConsumer<ProfileBloc, ProfileState>(
      listenWhen: (prev, curr) =>
          (curr.profileNeedsRefresh && !prev.profileNeedsRefresh) ||
          (curr.toastMessage != null && curr.toastMessage != prev.toastMessage),
      listener: (context, state) {
        if (state.profileNeedsRefresh) {
          context.read<AuthBloc>().add(const AuthProfileRefreshed());
        }
        if (state.toastMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toastMessage!)));
        }
      },
      builder: (context, state) {
        final bloc = context.read<ProfileBloc>();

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
                        Row(
                          children: [
                            Text(user.avatar, style: const TextStyle(fontSize: 36)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${user.username} (${user.country})',
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    'W ${user.wins} • L ${user.losses} • D ${user.draws} • Puzzles ${user.puzzlesSolved}',
                                    style: const TextStyle(color: ChessColors.textMuted),
                                  ),
                                  if (user.bio.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(user.bio, style: const TextStyle(fontSize: 12)),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Notifications',
                              onPressed: () => _showNotificationsDialog(context, state),
                              icon: Badge(
                                isLabelVisible: state.unreadCount > 0,
                                label: Text('${state.unreadCount}'),
                                child: const Icon(Icons.notifications_outlined),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _showEditProfileDialog(context, user),
                              icon: const Icon(Icons.edit, size: 16),
                              label: const Text('Edit Profile'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _showSecurityDialog(context, user),
                              icon: const Icon(Icons.security, size: 16),
                              label: const Text('Security'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
                              ),
                              icon: const Icon(Icons.workspace_premium, size: 16),
                              label: const Text('Membership'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => context.read<AuthBloc>().add(const AuthLogoutRequested()),
                              icon: const Icon(Icons.logout, size: 16),
                              label: const Text('Sign Out'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _ratingBadge('⚡ Bullet', user.bulletRating),
                            _ratingBadge('🔥 Blitz', user.blitzRating),
                            _ratingBadge('⏱️ Rapid', user.rapidRating),
                            _ratingBadge('🏛️ Classical', user.classicalRating),
                            _ratingBadge('🧩 Puzzles', user.puzzleRating),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ChessColors.panel,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: ChessColors.border),
                    ),
                    child: Row(
                      children: [
                        const Text('Board Theme:', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            children: BoardThemePreset.presets.map((preset) {
                              final selected = preset.id == boardTheme.id;
                              return ChoiceChip(
                                label: Text(preset.name),
                                selected: selected,
                                selectedColor: ChessColors.green,
                                labelStyle: TextStyle(color: selected ? Colors.black : Colors.white),
                                onSelected: (_) => onChangeTheme(preset),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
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
                            const Text('🏆 Leaderboard', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            DropdownButton<String>(
                              value: state.category,
                              dropdownColor: ChessColors.card,
                              items: const [
                                DropdownMenuItem(value: 'rapid', child: Text('Rapid')),
                                DropdownMenuItem(value: 'blitz', child: Text('Blitz')),
                                DropdownMenuItem(value: 'bullet', child: Text('Bullet')),
                                DropdownMenuItem(value: 'puzzle', child: Text('Puzzles')),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  bloc.add(ProfileCategoryChanged(userId: user.id, category: v));
                                }
                              },
                            ),
                          ],
                        ),
                        if (state.loading)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator(color: ChessColors.green)),
                          )
                        else
                          ...List.generate(state.leaderboard.length, (i) {
                            final p = state.leaderboard[i];
                            final elo = state.category == 'blitz'
                                ? p.blitzRating
                                : state.category == 'bullet'
                                    ? p.bulletRating
                                    : state.category == 'puzzle'
                                        ? p.puzzleRating
                                        : p.rapidRating;
                            return ListTile(
                              dense: true,
                              leading: Text('#${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              title: Text('${p.avatar} ${p.username}'),
                              trailing: Text(
                                '$elo',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: ChessColors.green),
                              ),
                            );
                          }),
                      ],
                    ),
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
                        const Text('📜 Game History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        if (state.games.isEmpty)
                          const Text('No games played yet.', style: TextStyle(color: ChessColors.textMuted))
                        else
                          ...state.games.map((g) => ListTile(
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
        );
      },
    );
  }

  Widget _ratingBadge(String label, int rating) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ChessColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ChessColors.border),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: ChessColors.textMuted)),
          const SizedBox(height: 4),
          Text('$rating', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
