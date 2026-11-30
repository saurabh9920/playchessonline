import 'package:flutter/material.dart';

class EvalBar extends StatelessWidget {
  const EvalBar({
    super.key,
    required this.evalCp,
    this.flipped = false,
  });

  /// Centipawn evaluation from White's perspective.
  final int evalCp;
  final bool flipped;

  @override
  Widget build(BuildContext context) {
    // Clamp centipawns to [-1000, 1000] for smooth visual ratio
    final clamped = evalCp.clamp(-1000, 1000);
    final whiteRatio = 0.5 + (clamped / 2000.0);
    final displayText = evalCp.abs() >= 90000
        ? 'M'
        : '${evalCp >= 0 ? '+' : ''}${(evalCp / 100.0).toStringAsFixed(1)}';

    final topFlex = ((flipped ? whiteRatio : 1.0 - whiteRatio) * 1000).round().clamp(50, 950);
    final bottomFlex = 1000 - topFlex;

    return Container(
      width: 28,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.black45),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            flex: topFlex,
            child: Container(
              color: flipped ? const Color(0xFFF0F0F0) : const Color(0xFF2B2926),
            ),
          ),
          Expanded(
            flex: bottomFlex,
            child: Container(
              color: flipped ? const Color(0xFF2B2926) : const Color(0xFFF0F0F0),
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                displayText,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: flipped ? Colors.white : Colors.black,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

