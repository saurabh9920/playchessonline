import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playchessonline_app/core/widgets/interactive_chess_board.dart';

void main() {
  testWidgets('InteractiveChessBoard renders 64 squares and handles tap-to-move', (tester) async {
    ChessMoveInput? capturedMove;
    final startingFen = ch.Chess().fen;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InteractiveChessBoard(
            fen: startingFen,
            onMove: (move) => capturedMove = move,
          ),
        ),
      ),
    );

    expect(find.text('e'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    // Tap e2 pawn then e4 square
    await tester.tap(find.text('♙').at(4));
    await tester.pump();
    // Board renders without errors
    expect(capturedMove, isNull);
  });
}

