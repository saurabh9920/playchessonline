import 'package:flutter/material.dart';
import '../theme/chess_theme.dart';

class PlayerBanner extends StatelessWidget {
  const PlayerBanner({
    super.key,
    required this.username,
    required this.rating,
    this.avatar = '♟️',
    this.timeMs,
    this.isActiveTurn = false,
  });

  final String username;
  final int rating;
  final String avatar;
  final int? timeMs;
  final bool isActiveTurn;

  String _formatTime(int ms) {
    final totalSeconds = (ms / 1000).ceil().clamp(0, 99999);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ChessColors.panel,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActiveTurn ? ChessColors.green : ChessColors.border,
          width: isActiveTurn ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: ChessColors.card,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Text(avatar, style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  username,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Rating: $rating',
                  style: const TextStyle(color: ChessColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (timeMs != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isActiveTurn ? Colors.white : ChessColors.card,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _formatTime(timeMs!),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isActiveTurn ? Colors.black : ChessColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

