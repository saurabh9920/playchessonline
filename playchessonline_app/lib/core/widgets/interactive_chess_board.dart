import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import '../theme/chess_theme.dart';

class ChessMoveInput {
  const ChessMoveInput({
    required this.from,
    required this.to,
    this.promotion,
  });

  final String from;
  final String to;
  final String? promotion;
}

class InteractiveChessBoard extends StatefulWidget {
  const InteractiveChessBoard({
    super.key,
    required this.fen,
    required this.onMove,
    this.flipped = false,
    this.interactive = true,
    this.allowedColor,
    this.lastFrom,
    this.lastTo,
    this.premoveFrom,
    this.premoveTo,
    this.theme = const BoardThemePreset(
      id: 'green',
      name: 'Classic Green',
      lightSquare: Color(0xFFEEEED2),
      darkSquare: Color(0xFF769656),
      highlight: Color(0xFFF6F669),
    ),
  });

  final String fen;
  final void Function(ChessMoveInput move) onMove;
  final bool flipped;
  final bool interactive;
  final ch.Color? allowedColor;
  final String? lastFrom;
  final String? lastTo;
  final String? premoveFrom;
  final String? premoveTo;
  final BoardThemePreset theme;

  @override
  State<InteractiveChessBoard> createState() => _InteractiveChessBoardState();
}

class _InteractiveChessBoardState extends State<InteractiveChessBoard> {
  String? _selectedSquare;
  Set<String> _legalTargets = {};

  static const _files = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
  static const _ranks = ['8', '7', '6', '5', '4', '3', '2', '1'];

  ch.Chess get _game => ch.Chess.fromFEN(widget.fen);

  void _selectSquare(String square) {
    final game = _game;
    final piece = game.get(square);

    // If a square is already selected and tapped square is a legal target -> execute move
    if (_selectedSquare != null && _legalTargets.contains(square)) {
      _attemptMove(_selectedSquare!, square);
      return;
    }

    // If tapping own piece (or allowed color piece)
    if (piece != null &&
        (widget.allowedColor == null || piece.color == widget.allowedColor) &&
        piece.color == game.turn) {
      final moves = game.moves({'square': square, 'verbose': true});
      setState(() {
        _selectedSquare = square;
        _legalTargets = moves.map((m) => m['to'] as String).toSet();
      });
    } else if (_selectedSquare != null &&
        widget.allowedColor != null &&
        game.turn != widget.allowedColor) {
      // Allow premove selection when waiting for opponent
      _attemptMove(_selectedSquare!, square);
    } else if (piece != null &&
        widget.allowedColor != null &&
        piece.color == widget.allowedColor &&
        game.turn != widget.allowedColor) {
      setState(() {
        _selectedSquare = square;
        _legalTargets = {};
      });
    } else {
      setState(() {
        _selectedSquare = null;
        _legalTargets = {};
      });
    }
  }

  Future<void> _attemptMove(String from, String to) async {
    final game = _game;
    final piece = game.get(from);

    String? promotion;
    if (piece != null && piece.type == ch.PieceType.PAWN) {
      final targetRank = to[1];
      if ((piece.color == ch.Color.WHITE && targetRank == '8') ||
          (piece.color == ch.Color.BLACK && targetRank == '1')) {
        promotion = await _showPromotionDialog(piece.color);
        if (promotion == null) {
          setState(() {
            _selectedSquare = null;
            _legalTargets = {};
          });
          return;
        }
      }
    }

    setState(() {
      _selectedSquare = null;
      _legalTargets = {};
    });

    widget.onMove(ChessMoveInput(from: from, to: to, promotion: promotion));
  }

  Future<String?> _showPromotionDialog(ch.Color color) {
    final pieces = [
      ('q', color == ch.Color.WHITE ? '♕' : '♛', 'Queen'),
      ('r', color == ch.Color.WHITE ? '♖' : '♜', 'Rook'),
      ('b', color == ch.Color.WHITE ? '♗' : '♝', 'Bishop'),
      ('n', color == ch.Color.WHITE ? '♘' : '♞', 'Knight'),
    ];
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ChessColors.panel,
        title: const Text('Promote Pawn'),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: pieces
              .map(
                (p) => InkWell(
                  onTap: () => Navigator.of(ctx).pop(p.$1),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ChessColors.card,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(p.$2, style: const TextStyle(fontSize: 34)),
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  String _pieceGlyph(ch.Piece piece) {
    final isWhite = piece.color == ch.Color.WHITE;
    switch (piece.type) {
      case ch.PieceType.KING:
        return isWhite ? '♔' : '♚';
      case ch.PieceType.QUEEN:
        return isWhite ? '♕' : '♛';
      case ch.PieceType.ROOK:
        return isWhite ? '♖' : '♜';
      case ch.PieceType.BISHOP:
        return isWhite ? '♗' : '♝';
      case ch.PieceType.KNIGHT:
        return isWhite ? '♘' : '♞';
      case ch.PieceType.PAWN:
        return isWhite ? '♙' : '♟';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final inCheck = game.in_check;

    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Column(
          children: List.generate(8, (rowIdx) {
            final rankIdx = widget.flipped ? 7 - rowIdx : rowIdx;
            final rank = _ranks[rankIdx];

            return Expanded(
              child: Row(
                children: List.generate(8, (colIdx) {
                  final fileIdx = widget.flipped ? 7 - colIdx : colIdx;
                  final file = _files[fileIdx];
                  final square = '$file$rank';
                  final isLight = (rankIdx + fileIdx) % 2 == 0;
                  final piece = game.get(square);

                  final isSelected = _selectedSquare == square;
                  final isLastMove = widget.lastFrom == square || widget.lastTo == square;
                  final isPremove = widget.premoveFrom == square || widget.premoveTo == square;
                  final isLegalTarget = _legalTargets.contains(square);
                  final isCheckKing =
                      inCheck && piece != null && piece.type == ch.PieceType.KING && piece.color == game.turn;

                  Color bgColor = isLight ? widget.theme.lightSquare : widget.theme.darkSquare;
                  if (isLastMove || isSelected) {
                    bgColor = Color.alphaBlend(
                      widget.theme.highlight.withValues(alpha: 0.52),
                      bgColor,
                    );
                  }
                  if (isPremove) {
                    bgColor = Color.alphaBlend(
                      Colors.lightBlueAccent.withValues(alpha: 0.45),
                      bgColor,
                    );
                  }

                  final pieceWidget = piece == null
                      ? null
                      : FittedBox(
                          fit: BoxFit.contain,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(
                              _pieceGlyph(piece),
                              style: TextStyle(
                                fontSize: 44,
                                height: 1.0,
                                color: piece.color == ch.Color.WHITE ? Colors.white : const Color(0xFF1A1A1A),
                                shadows: piece.color == ch.Color.WHITE
                                    ? const [
                                        Shadow(color: Colors.black87, blurRadius: 2, offset: Offset(0, 1)),
                                      ]
                                    : const [
                                        Shadow(color: Colors.white30, blurRadius: 1),
                                      ],
                              ),
                            ),
                          ),
                        );

                  return Expanded(
                    child: DragTarget<String>(
                      onWillAcceptWithDetails: (details) => widget.interactive && details.data != square,
                      onAcceptWithDetails: (details) {
                        if (!widget.interactive) return;
                        _attemptMove(details.data, square);
                      },
                      builder: (context, candidateData, rejectedData) {
                        return GestureDetector(
                          onTap: widget.interactive ? () => _selectSquare(square) : null,
                          child: Container(
                            decoration: BoxDecoration(
                              color: bgColor,
                              gradient: isCheckKing
                                  ? const RadialGradient(
                                      colors: [Color(0xFFFF3B30), Color(0x00FF3B30)],
                                    )
                                  : null,
                            ),
                            child: Stack(
                              children: [
                                if (colIdx == 0)
                                  Positioned(
                                    top: 2,
                                    left: 3,
                                    child: Text(
                                      rank,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isLight
                                            ? widget.theme.darkSquare
                                            : widget.theme.lightSquare,
                                      ),
                                    ),
                                  ),
                                if (rowIdx == 7)
                                  Positioned(
                                    bottom: 1,
                                    right: 3,
                                    child: Text(
                                      file,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isLight
                                            ? widget.theme.darkSquare
                                            : widget.theme.lightSquare,
                                      ),
                                    ),
                                  ),
                                if (pieceWidget != null)
                                  Center(
                                    child: widget.interactive &&
                                            (widget.allowedColor == null ||
                                                piece!.color == widget.allowedColor)
                                        ? Draggable<String>(
                                            data: square,
                                            feedback: SizedBox(
                                              width: 56,
                                              height: 56,
                                              child: Material(
                                                color: Colors.transparent,
                                                child: pieceWidget,
                                              ),
                                            ),
                                            childWhenDragging: Opacity(
                                              opacity: 0.3,
                                              child: pieceWidget,
                                            ),
                                            child: pieceWidget,
                                          )
                                        : pieceWidget,
                                  ),
                                if (isLegalTarget)
                                  Center(
                                    child: piece == null
                                        ? Container(
                                            width: 14,
                                            height: 14,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.25),
                                              shape: BoxShape.circle,
                                            ),
                                          )
                                        : Container(
                                            margin: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.black.withValues(alpha: 0.3),
                                                width: 4,
                                              ),
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                }),
              ),
            );
          }),
        ),
      ),
    );
  }
}

