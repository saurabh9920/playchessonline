import { Chess } from 'chess.js';

export const ECO_OPENINGS = [
  { eco: 'C50', name: 'Italian Game', moves: ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4'] },
  { eco: 'C53', name: 'Italian Game: Classical Variation', moves: ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5'] },
  { eco: 'C60', name: 'Ruy Lopez', moves: ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5'] },
  { eco: 'C42', name: 'Petrov Defense', moves: ['e4', 'e5', 'Nf3', 'Nf6'] },
  { eco: 'C20', name: "King's Pawn Game", moves: ['e4', 'e5'] },
  { eco: 'B20', name: 'Sicilian Defense', moves: ['e4', 'c5'] },
  { eco: 'B50', name: 'Sicilian Defense: Open', moves: ['e4', 'c5', 'Nf3', 'd6'] },
  { eco: 'C00', name: 'French Defense', moves: ['e4', 'e6'] },
  { eco: 'B10', name: 'Caro-Kann Defense', moves: ['e4', 'c6'] },
  { eco: 'B01', name: 'Scandinavian Defense', moves: ['e4', 'd5'] },
  { eco: 'D30', name: "Queen's Gambit Declined", moves: ['d4', 'd5', 'c4', 'e6'] },
  { eco: 'D10', name: "Queen's Gambit: Slav Defense", moves: ['d4', 'd5', 'c4', 'c6'] },
  { eco: 'D20', name: "Queen's Gambit Accepted", moves: ['d4', 'd5', 'c4', 'dxc4'] },
  { eco: 'D06', name: "Queen's Gambit", moves: ['d4', 'd5', 'c4'] },
  { eco: 'D02', name: 'London System', moves: ['d4', 'd5', 'Nf3', 'Nf6', 'Bf4'] },
  { eco: 'E60', name: "King's Indian Defense", moves: ['d4', 'Nf6', 'c4', 'g6'] },
  { eco: 'E20', name: 'Nimzo-Indian Defense', moves: ['d4', 'Nf6', 'c4', 'e6', 'Nc3', 'Bb4'] },
  { eco: 'A45', name: 'Indian Defense', moves: ['d4', 'Nf6'] },
  { eco: 'A10', name: 'English Opening', moves: ['c4'] },
  { eco: 'A06', name: 'Réti Opening', moves: ['Nf3', 'd5'] },
  { eco: 'A04', name: 'Zukertort Opening', moves: ['Nf3'] },
  { eco: 'B00', name: "King's Pawn Opening", moves: ['e4'] },
  { eco: 'D00', name: "Queen's Pawn Opening", moves: ['d4'] },
];

/**
 * Classifies a list of SAN moves or a PGN string into { eco, name }.
 * @param {string[] | string} input
 */
export function detectOpening(input = []) {
  let sanMoves = Array.isArray(input) ? input : [];
  if (typeof input === 'string' && input.trim()) {
    try {
      const c = new Chess();
      c.loadPgn(input);
      sanMoves = c.history();
    } catch {
      sanMoves = [];
    }
  }

  let best = { eco: 'A00', name: 'Starting Position', matchLen: 0 };
  for (const entry of ECO_OPENINGS) {
    if (entry.moves.length > sanMoves.length) continue;
    let matched = true;
    for (let i = 0; i < entry.moves.length; i += 1) {
      if (sanMoves[i] !== entry.moves[i]) {
        matched = false;
        break;
      }
    }
    if (matched && entry.moves.length > best.matchLen) {
      best = { eco: entry.eco, name: entry.name, matchLen: entry.moves.length };
    }
  }
  return { eco: best.eco, name: best.name };
}

/**
 * Queries opening statistics and popular continuations for a move prefix or FEN.
 */
export function queryOpeningExplorer({ moves = [], fen = null, games = [] } = {}) {
  const prefix = Array.isArray(moves) ? moves.filter(Boolean) : [];
  const chess = new Chess();
  if (fen) {
    chess.load(fen);
  } else {
    for (const san of prefix) {
      const m = chess.move(san);
      if (!m) break;
    }
  }

  const opening = detectOpening(prefix);
  const continuationMap = new Map();

  let totalGames = 0;
  let whiteWins = 0;
  let draws = 0;
  let blackWins = 0;

  for (const g of games) {
    const gMoves = Array.isArray(g.moves) ? g.moves : [];
    if (gMoves.length < prefix.length) continue;
    let matches = true;
    for (let i = 0; i < prefix.length; i += 1) {
      if (gMoves[i] !== prefix[i]) {
        matches = false;
        break;
      }
    }
    if (!matches) continue;

    totalGames += 1;
    if (g.result === '1-0') whiteWins += 1;
    else if (g.result === '0-1') blackWins += 1;
    else draws += 1;

    const nextSan = gMoves[prefix.length];
    if (nextSan) {
      const stat = continuationMap.get(nextSan) || { san: nextSan, games: 0, whiteWins: 0, draws: 0, blackWins: 0 };
      stat.games += 1;
      if (g.result === '1-0') stat.whiteWins += 1;
      else if (g.result === '0-1') stat.blackWins += 1;
      else stat.draws += 1;
      continuationMap.set(nextSan, stat);
    }
  }

  // Merge theoretical ECO book continuations if platform games are sparse
  for (const entry of ECO_OPENINGS) {
    if (entry.moves.length <= prefix.length) continue;
    let matches = true;
    for (let i = 0; i < prefix.length; i += 1) {
      if (entry.moves[i] !== prefix[i]) {
        matches = false;
        break;
      }
    }
    if (matches) {
      const nextSan = entry.moves[prefix.length];
      if (!continuationMap.has(nextSan)) {
        continuationMap.set(nextSan, {
          san: nextSan,
          eco: entry.eco,
          openingName: entry.name,
          games: 0,
          whiteWins: 0,
          draws: 0,
          blackWins: 0,
          isBookMove: true,
        });
      }
    }
  }

  return {
    fen: chess.fen(),
    opening,
    totalGames,
    whiteWins,
    draws,
    blackWins,
    continuations: [...continuationMap.values()].sort((a, b) => b.games - a.games).slice(0, 12),
  };
}

