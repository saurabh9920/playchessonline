import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/chess_theme.dart';
import '../../auth/presentation/bloc/auth_bloc.dart';
import '../domain/repositories/i_social_repository.dart';
import 'bloc/community_bloc.dart';

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (ctx) => CommunityBloc(repository: ctx.read<ISocialRepository>())
        ..add(const CommunityLoadedRequested()),
      child: const _CommunityView(),
    );
  }
}

class _CommunityView extends StatefulWidget {
  const _CommunityView();

  @override
  State<_CommunityView> createState() => _CommunityViewState();
}

class _CommunityViewState extends State<_CommunityView> {
  final _searchCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final myId = context.watch<AuthBloc>().state.user?.id;

    return BlocConsumer<CommunityBloc, CommunityState>(
      listenWhen: (prev, curr) =>
          (curr.toastMessage != null && curr.toastMessage != prev.toastMessage) ||
          (curr.selectedTournament != null && curr.selectedTournament != prev.selectedTournament),
      listener: (context, state) {
        if (state.toastMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.toastMessage!)));
        }
        if (state.selectedTournament != null) {
          final t = state.selectedTournament!;
          final bloc = context.read<CommunityBloc>();
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: ChessColors.panel,
              title: Text(t.name),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${t.format} • ${t.timeControl} • Round ${t.currentRound}/${t.totalRounds}'),
                    const Divider(color: ChessColors.border),
                    const Text('Standings', style: TextStyle(fontWeight: FontWeight.bold)),
                    if (t.standings.isEmpty)
                      const Text('No participants yet.', style: TextStyle(color: ChessColors.textMuted))
                    else
                      ...t.standings.take(10).map((s) => Text('${s.username} — ${s.score} pts')),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    bloc.add(const CommunityTournamentDetailsCleared());
                    Navigator.pop(ctx);
                  },
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        }
      },
      builder: (context, state) {
        final bloc = context.read<CommunityBloc>();
        if (state.loading) {
          return const Center(child: CircularProgressIndicator(color: ChessColors.green));
        }

        return RefreshIndicator(
          onRefresh: () async => bloc.add(const CommunityLoadedRequested()),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Tournaments', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...state.tournaments.map((t) => Card(
                    color: ChessColors.card,
                    child: ListTile(
                      onTap: () => bloc.add(CommunityTournamentDetailsRequested(t.id)),
                      leading: const Icon(Icons.emoji_events, color: Colors.amber),
                      title: Text(t.name),
                      subtitle: Text('${t.format} • ${t.timeControl} • ${t.participantCount}/${t.maxPlayers} players'),
                      trailing: ElevatedButton(
                        onPressed: () => bloc.add(CommunityTournamentJoined(t.id)),
                        child: const Text('Join'),
                      ),
                    ),
                  )),
              const SizedBox(height: 20),
              const Text('Chess Clubs', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...state.clubs.map((c) => Card(
                    color: ChessColors.card,
                    child: ListTile(
                      leading: const Icon(Icons.groups, color: ChessColors.green),
                      title: Text(c.name),
                      subtitle: Text('${c.description} • ${c.memberCount} members'),
                      trailing: OutlinedButton(
                        onPressed: () => bloc.add(CommunityClubJoined(c.id)),
                        child: const Text('Join'),
                      ),
                    ),
                  )),
              const SizedBox(height: 20),
              const Text('Friends & Direct Messages', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: const InputDecoration(hintText: 'Search username to add friend...', isDense: true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => bloc.add(CommunityUsersSearched(_searchCtrl.text)),
                    child: const Text('Search'),
                  ),
                ],
              ),
              ...state.searchResults.map((u) => ListTile(
                    dense: true,
                    title: Text('${u.avatar} ${u.username}'),
                    trailing: TextButton(
                      onPressed: () => bloc.add(CommunityFriendRequestSent(u.id)),
                      child: const Text('Add Friend'),
                    ),
                  )),
              ...state.friendships.map((f) {
                final peerId = f.requesterId == myId ? f.receiverId : f.requesterId;
                return Card(
                  color: ChessColors.card,
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text('Friend: $peerId'),
                    subtitle: Text('Status: ${f.status}'),
                    trailing: f.status == 'pending' && f.receiverId == myId
                        ? ElevatedButton(
                            onPressed: () => bloc.add(CommunityFriendAccepted(f.id)),
                            child: const Text('Accept'),
                          )
                        : TextButton(
                            onPressed: () => bloc.add(CommunityConversationOpened(peerId)),
                            child: const Text('Message'),
                          ),
                  ),
                );
              }),
              if (state.selectedPeerId != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ChessColors.panel,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: ChessColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Chat with ${state.selectedPeerId}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      ...state.messages.map((m) => Text('${m.senderId}: ${m.content}')),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _msgCtrl,
                              decoration: const InputDecoration(hintText: 'Write a message...', isDense: true),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.send, color: ChessColors.green),
                            onPressed: () {
                              bloc.add(CommunityMessageSent(_msgCtrl.text));
                              _msgCtrl.clear();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
