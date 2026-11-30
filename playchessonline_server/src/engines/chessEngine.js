import { Chess } from 'chess.js';

const PIECE_VALUES = {
  p: 100,
  n: 320,
  b: 330,
  r: 500,
  q: 900,
  k: 20000,
};

// Piece-square tables from White's perspective (rank 8 at index 0 -> rank 1 at index 7)
const PST = {
  p: [
    [0, 0, 0, 0, 0, 0, 0, 0],
    [50, 50, 50, 50, 50, 50, 50, 50],
    [10, 10, 20, 30, 30, 20, 10, 10],
    [5, 5, 10, 27, 27, 10, 5, 5],
    [0, 0, 0, 24, 24, 0, 0, 0],
    [5, -5, -10, 0, 0, -10, -5, 5],
    [5, 10, 10, -22, -22, 10, 10, 5],
    [0, 0, 0, 0, 0, 0, 0, 0],
  ],
  n: [
    [-50, -40, -30, -30, -30, -30, -40, -50],
    [-40, -20, 0, 0, 0, 0, -20, -40],
    [-30, 0, 10, 15, 15, 10, 0, -30],
    [-30, 5, 15, 20, 20, 15, 5, -30],
    [-30, 0, 15, 20, 20, 15, 0, -30],
    [-30, 5, 10, 15, 15, 10, 5, -30],
    [-40, -20, 0, 5, 5, 0, -20, -40],
    [-50, -40, -30, -30, -30, -30, -40, -50],
  ],
  b: [
    [-20, -10, -10, -10, -10, -10, -10, -20],
    [-10, 0, 0, 0, 0, 0, 0, -10],
    [-10, 0, 5, 10, 10, 5, 0, -10],
    [-10, 5, 5, 10, 10, 5, 5, -10],
    [-10, 0, 10, 10, 10, 10, 0, -10],
    [-10, 10, 10, 10, 10, 10, 10, -10],
    [-10, 5, 0, 0, 0, 0, 5, -10],
    [-20, -10, -10, -10, -10, -10, -10, -20],
  ],
  r: [
    [0, 0, 0, 0, 0, 0, 0, 0],
    [5, 10, 10, 10, 10, 10, 10, 5],
    [-5, 0, 0, 0, 0, 0, 0, -5],
    [-5, 0, 0, 0, 0, 0, 0, -5],
    [-5, 0, 0, 0, 0, 0, 0, -5],
    [-5, 0, 0, 0, 0, 0, 0, -5],
    [-5, 0, 0, 0, 0, 0, 0, -5],
    [0, 0, 0, 5, 5, 0, 0, 0],
  ],
  q: [
    [-20, -10, -10, -5, -5, -10, -10, -20],
    [-10, 0, 0, 0, 0, 0, 0, -10],
    [-10, 0, 5, 5, 5, 5, 0, -10],
    [-5, 0, 5, 5, 5, 5, 0, -5],
    [0, 0, 5, 5, 5, 5, 0, -5],
    [-10, 5, 5, 5, 5, 5, 0, -10],
    [-10, 0, 5, 0, 0, 0, 0, -10],
    [-20, -10, -10, -5, -5, -10, -10, -20],
  ],
  k: [
    [-30, -40, -40, -50, -50, -40, -40, -30],
    [-30, -40, -40, -50, -50, -40, -40, -30],
    [-30, -40, -40, -50, -50, -40, -40, -30],
    [-30, -40, -40, -50, -50, -40, -40, -30],
    [-20, -30, -30, -40, -40, -30, -30, -20],
    [-10, -20, -20, -20, -20, -20, -20, -10],
    [20, 20, 0, 0, 0, 0, 20, 20],
    [20, 30, 10, 0, 0, 10, 30, 20],
  ],
};

/**
 * Static board evaluation in centipawns from White's perspective.
 * Positive = White advantage, Negative = Black advantage.
 */
export function evaluateBoard(chess) {
  if (chess.isCheckmate()) {
    return chess.turn() === 'w' ? -99999 : 99999;
  }
  if (chess.isDraw() || chess.isStalemate() || chess.isThreefoldRepetition() || chess.isInsufficientMaterial()) {
    return 0;
  }

  const board = chess.board();
  let score = 0;

  for (let r = 0; r < 8; r++) {
    for (let c = 0; c < 8; c++) {
      const piece = board[r][c];
      if (!piece) continue;
      const base = PIECE_VALUES[piece.type] || 0;
      const pstRow = piece.color === 'w' ? r : 7 - r;
      const positional = PST[piece.type]?.[pstRow]?.[c] || 0;
      const value = base + positional;
      score += piece.color === 'w' ? value : -value;
    }
  }

  return score;
}

function orderMoves(moves) {
  return moves.sort((a, b) => {
    const scoreA = (a.captured ? PIECE_VALUES[a.captured] * 10 : 0) + (a.promotion ? 800 : 0) + (a.san.includes('+') ? 50 : 0);
    const scoreB = (b.captured ? PIECE_VALUES[b.captured] * 10 : 0) + (b.promotion ? 800 : 0) + (b.san.includes('+') ? 50 : 0);
    return scoreB - scoreA;
  });
}

function minimax(chess, depth, alpha, beta, maximizingWhite) {
  if (depth === 0 || chess.isGameOver()) {
    return evaluateBoard(chess);
  }

  const moves = orderMoves(chess.moves({ verbose: true }));
  if (maximizingWhite) {
    let maxEval = -Infinity;
    for (const move of moves) {
      chess.move(move);
      const ev = minimax(chess, depth - 1, alpha, beta, false);
      chess.undo();
      if (ev > maxEval) maxEval = ev;
      if (ev > alpha) alpha = ev;
      if (beta <= alpha) break;
    }
    return maxEval;
  } else {
    let minEval = Infinity;
    for (const move of moves) {
      chess.move(move);
      const ev = minimax(chess, depth - 1, alpha, beta, true);
      chess.undo();
      if (ev < minEval) minEval = ev;
      if (ev < beta) beta = ev;
      if (beta <= alpha) break;
    }
    return minEval;
  }
}

/**
 * Finds the best move (and evaluation) for the current position.
 */
export function findBestMove(fen, depth = 2, randomness = 0) {
  const chess = new Chess(fen);
  const moves = orderMoves(chess.moves({ verbose: true }));
  if (moves.length === 0) return null;

  if (randomness > 0 && Math.random() < randomness) {
    const randomMove = moves[Math.floor(Math.random() * moves.length)];
    return {
      move: randomMove,
      evalCp: evaluateBoard(chess),
    };
  }

  const maximizingWhite = chess.turn() === 'w';
  let bestMove = moves[0];
  let bestScore = maximizingWhite ? -Infinity : Infinity;

  const scoredMoves = [];

  for (const move of moves) {
    chess.move(move);
    const score = minimax(chess, Math.max(0, depth - 1), -Infinity, Infinity, !maximizingWhite);
    chess.undo();
    scoredMoves.push({ move, score });

    if (maximizingWhite ? score > bestScore : score < bestScore) {
      bestScore = score;
      bestMove = move;
    }
  }

  // Slight variety among equally top-scoring moves
  const topMoves = scoredMoves.filter((m) => Math.abs(m.score - bestScore) <= 8);
  if (topMoves.length > 1) {
    bestMove = topMoves[Math.floor(Math.random() * topMoves.length)].move;
  }

  return {
    move: bestMove,
    evalCp: bestScore,
    topLines: scoredMoves
      .sort((a, b) => (maximizingWhite ? b.score - a.score : a.score - b.score))
      .slice(0, 3)
      .map((item) => ({
        san: item.move.san,
        uci: `${item.move.from}${item.move.to}${item.move.promotion || ''}`,
        evalCp: item.score,
      })),
  };
}

function classifyMove(cpLoss, isBest) {
  if (isBest) return 'Best';
  if (cpLoss <= 15) return 'Excellent';
  if (cpLoss <= 40) return 'Good';
  if (cpLoss <= 100) return 'Inaccuracy';
  if (cpLoss <= 220) return 'Mistake';
  return 'Blunder';
}

/**
 * Analyzes a full game from PGN or move list and returns per-move evals, classifications, and accuracy.
 */
export function analyzeGame({ pgn, fen, depth = 2 }) {
  const chess = new Chess();
  if (pgn) {
    chess.loadPgn(pgn);
  } else if (fen) {
    chess.load(fen);
    return {
      summary: { whiteAccuracy: 100, blackAccuracy: 100 },
      analysis: [],
      currentEval: findBestMove(fen, depth),
    };
  }

  const history = chess.history({ verbose: true });
  const replay = new Chess();
  const analysis = [];

  let whiteLossSum = 0;
  let whiteMoves = 0;
  let blackLossSum = 0;
  let blackMoves = 0;

  const counts = {
    white: { Best: 0, Excellent: 0, Good: 0, Inaccuracy: 0, Mistake: 0, Blunder: 0 },
    black: { Best: 0, Excellent: 0, Good: 0, Inaccuracy: 0, Mistake: 0, Blunder: 0 },
  };

  for (let i = 0; i < history.length; i++) {
    const played = history[i];
    const side = played.color === 'w' ? 'white' : 'black';
    const bestBefore = findBestMove(replay.fen(), Math.min(depth, 2), 0);
    const bestEval = bestBefore ? bestBefore.evalCp : evaluateBoard(replay);
    const bestSan = bestBefore?.move?.san;

    replay.move(played);
    const afterBest = findBestMove(replay.fen(), Math.min(depth, 2), 0);
    const evalAfter = afterBest ? afterBest.evalCp : evaluateBoard(replay);

    const cpLossRaw = side === 'white' ? bestEval - evalAfter : evalAfter - bestEval;
    const cpLoss = Math.max(0, Math.min(1000, cpLossRaw));
    const isBest = played.san === bestSan || cpLoss <= 5;
    const classification = classifyMove(cpLoss, isBest);

    counts[side][classification] += 1;
    if (side === 'white') {
      whiteLossSum += Math.min(cpLoss, 300);
      whiteMoves++;
    } else {
      blackLossSum += Math.min(cpLoss, 300);
      blackMoves++;
    }

    analysis.push({
      ply: i + 1,
      moveNumber: Math.floor(i / 2) + 1,
      color: side,
      san: played.san,
      uci: `${played.from}${played.to}${played.promotion || ''}`,
      fen: replay.fen(),
      evalCp: evalAfter,
      bestMoveSan: bestSan || played.san,
      cpLoss,
      classification,
    });
  }

  const toAccuracy = (avgLoss) => Math.max(10, Math.min(99.5, Number((100 * Math.exp(-avgLoss / 180)).toFixed(1))));

  return {
    summary: {
      whiteAccuracy: whiteMoves ? toAccuracy(whiteLossSum / whiteMoves) : 100,
      blackAccuracy: blackMoves ? toAccuracy(blackLossSum / blackMoves) : 100,
      counts,
    },
    analysis,
  };
}

