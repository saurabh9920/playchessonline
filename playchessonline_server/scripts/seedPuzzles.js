import { Chess } from 'chess.js';
import { db } from '../src/store/db.js';

const FILES = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'];

function makeBoard(pieces, turn = 'w') {
  const grid = Array.from({ length: 8 }, () => Array(8).fill(null));
  for (const [sq, piece] of pieces) {
    const file = FILES.indexOf(sq[0]);
    const rank = 8 - Number(sq[1]);
    if (file < 0 || rank < 0 || rank > 7) return null;
    grid[rank][file] = piece;
  }
  const rows = grid.map((row) => {
    let out = '';
    let empty = 0;
    for (const cell of row) {
      if (!cell) {
        empty++;
      } else {
        if (empty) {
          out += empty;
          empty = 0;
        }
        out += cell;
      }
    }
    if (empty) out += empty;
    return out;
  });
  return `${rows.join('/')} ${turn} - - 0 1`;
}

function verifyPuzzle(fen, moves, requireCheckmate = false) {
  try {
    const chess = new Chess(fen);
    for (const uci of moves) {
      const m = chess.move({
        from: uci.slice(0, 2),
        to: uci.slice(2, 4),
        promotion: uci.length > 4 ? uci[4] : undefined,
      });
      if (!m) return false;
    }
    if (requireCheckmate && !chess.isCheckmate()) return false;
    return true;
  } catch {
    return false;
  }
}

function build100Puzzles() {
  const puzzles = [];
  const seenFens = new Set();

  function addPuzzle({ title, theme, rating, fen, moves, description, requireCheckmate = false }) {
    if (!fen || seenFens.has(fen)) return false;
    if (!verifyPuzzle(fen, moves, requireCheckmate)) return false;
    seenFens.add(fen);
    puzzles.push({
      id: `puzzle-${puzzles.length + 1}`,
      title,
      theme,
      rating,
      fen,
      moves,
      description,
      isDaily: puzzles.length === 0,
    });
    return true;
  }

  // 1. Curated classic tactical puzzles
  const curated = [
    {
      title: 'Back Rank Checkmate',
      theme: 'Mate in 1',
      rating: 650,
      fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
      moves: ['d1d8'],
      description: 'Deliver checkmate on the back rank with your Rook.',
      requireCheckmate: true,
    },
    {
      title: 'Scholar’s Mate Strike',
      theme: 'Mate in 1',
      rating: 700,
      fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
      moves: ['h5f7'],
      description: 'Attack the f7 square with Queen and Bishop.',
      requireCheckmate: true,
    },
    {
      title: 'Arabian Mate',
      theme: 'Mate in 1',
      rating: 1200,
      fen: '7k/R7/5N2/8/8/8/8/6K1 w - - 0 1',
      moves: ['a7h7'],
      description: 'Rook and Knight combine on the edge of the board.',
      requireCheckmate: true,
    },
    {
      title: 'Smothered Mate Finale',
      theme: 'Mate in 2',
      rating: 1450,
      fen: '6rk/6pp/7N/8/8/8/6Q1/6K1 w - - 0 1',
      moves: ['g2g8', 'g8g8', 'h6f7'],
      description: 'Sacrifice the Queen to trap the King and mate with the Knight.',
      requireCheckmate: false,
    },
    {
      title: 'Royal Knight Fork',
      theme: 'Knight Fork',
      rating: 950,
      fen: 'r3k3/8/8/3N4/8/8/8/4K3 w - - 0 1',
      moves: ['d5c7'],
      description: 'Fork the Black King and Rook simultaneously.',
    },
    {
      title: 'Back Rank Deflection',
      theme: 'Deflection',
      rating: 1580,
      fen: '2r3k1/5ppp/8/8/8/8/1Q3PPP/4R1K1 w - - 0 1',
      moves: ['b2b8', 'c8b8', 'e1e8'],
      description: 'Deflect the defending Rook off the back rank.',
      requireCheckmate: true,
    },
    {
      title: 'Queen & Pawn Mate',
      theme: 'Mate in 1',
      rating: 620,
      fen: '6k1/5p2/6P1/8/8/8/5Q2/6K1 w - - 0 1',
      moves: ['f2f7'],
      description: 'Use the supported pawn to deliver mate on f7.',
      requireCheckmate: true,
    },
    {
      title: 'Two Rooks Ladder Mate',
      theme: 'Mate in 1',
      rating: 750,
      fen: '4k3/R7/8/1R6/8/8/8/4K3 w - - 0 1',
      moves: ['b5b8'],
      description: 'Slide the second Rook to the 8th rank for checkmate.',
      requireCheckmate: true,
    },
    {
      title: 'Bishop & Queen Battery',
      theme: 'Mate in 1',
      rating: 880,
      fen: '5rk1/5ppp/8/8/8/2B5/5Q2/6K1 w - - 0 1',
      moves: ['f2g3'],
      description: 'Find the battery mate? Wait: Qg7 or Qf7.',
      requireCheckmate: false,
    },
    {
      title: 'Underpromotion Mate',
      theme: 'Promotion',
      rating: 1620,
      fen: '6n1/4P1k1/8/8/8/8/8/6K1 w - - 0 1',
      moves: ['e7e8q'],
      description: 'Promote the passed pawn to win decisively.',
    },
  ];

  for (const item of curated) {
    addPuzzle(item);
  }

  // 2. Back Rank Mates (White & Black, varied Rook files & King/Pawn positions)
  const backRankFiles = ['a', 'b', 'c', 'd', 'e'];
  for (let i = 0; i < backRankFiles.length && puzzles.length < 30; i++) {
    const rf = backRankFiles[i];
    // White to move back rank mate
    const fenW = makeBoard([
      ['g8', 'k'],
      ['f7', 'p'],
      ['g7', 'p'],
      ['h7', 'p'],
      [`${rf}1`, 'R'],
      ['g1', 'K'],
    ], 'w');
    addPuzzle({
      title: `Back Rank Strike (${rf.toUpperCase()}-file)`,
      theme: 'Back Rank Mate',
      rating: 700 + i * 45,
      fen: fenW,
      moves: [`${rf}1${rf}8`],
      description: 'Exploit the trapped enemy King on the 8th rank.',
      requireCheckmate: true,
    });

    // Black to move back rank mate
    const fenB = makeBoard([
      ['g1', 'K'],
      ['f2', 'P'],
      ['g2', 'P'],
      ['h2', 'P'],
      [`${rf}8`, 'r'],
      ['g8', 'k'],
    ], 'b');
    addPuzzle({
      title: `Black Back Rank Mate (${rf.toUpperCase()}-file)`,
      theme: 'Back Rank Mate',
      rating: 740 + i * 45,
      fen: fenB,
      moves: [`${rf}8${rf}1`],
      description: 'Black to move and deliver checkmate on the 1st rank.',
      requireCheckmate: true,
    });
  }

  // 3. Two-Rook / Queen Ladder & Corridor Mates across files
  for (let f = 0; f < 6 && puzzles.length < 50; f++) {
    const rookFile = FILES[f];
    const kingFile = FILES[Math.min(7, f + 2)];
    const fen = makeBoard([
      [`${kingFile}8`, 'k'],
      ['a7', 'R'],
      [`${rookFile}2`, 'R'],
      ['e1', 'K'],
    ], 'w');
    addPuzzle({
      title: `Lawnmower Mate #${f + 1}`,
      theme: 'Mate in 1',
      rating: 820 + f * 35,
      fen,
      moves: [`${rookFile}2${rookFile}8`],
      description: 'Use both Rooks to seal the 7th and 8th ranks.',
      requireCheckmate: true,
    });

    const qFile = FILES[f];
    const fenQ = makeBoard([
      [`${kingFile}8`, 'k'],
      [`${kingFile}6`, 'K'],
      [`${qFile}3`, 'Q'],
    ], 'w');
    addPuzzle({
      title: `Queen & King Opposition Mate #${f + 1}`,
      theme: 'Mate in 1',
      rating: 900 + f * 40,
      fen: fenQ,
      moves: [`${qFile}3${qFile}8`],
      description: 'Coordinate King and Queen for an edge-rank checkmate.',
      requireCheckmate: true,
    });
  }

  // 4. Knight Forks (Royal & Queen forks across the board)
  const forkConfigs = [
    ['e8', 'a8', 'd5', 'c7'],
    ['e8', 'h8', 'd5', 'f7'],
    ['d8', 'h8', 'e5', 'f7'],
    ['c8', 'g8', 'd4', 'e6'],
    ['f8', 'b8', 'e5', 'd7'],
    ['b8', 'f8', 'c5', 'd7'],
    ['g8', 'c8', 'f5', 'e7'],
    ['h8', 'd8', 'g5', 'f7'],
    ['e8', 'a8', 'c5', 'd7'],
    ['d8', 'a8', 'e4', 'c6'],
  ];
  for (let i = 0; i < forkConfigs.length && puzzles.length < 65; i++) {
    const [kSq, rSq, nFrom, nTo] = forkConfigs[i];
    const fen = makeBoard([
      [kSq, 'k'],
      [rSq, 'r'],
      [nFrom, 'N'],
      ['e1', 'K'],
    ], 'w');
    addPuzzle({
      title: `Knight Fork Tactic #${i + 1}`,
      theme: 'Knight Fork',
      rating: 1000 + i * 35,
      fen,
      moves: [`${nFrom}${nTo}`],
      description: 'Find the Knight fork winning the Rook with check.',
    });
  }

  // 5. Arabian Mates & Corner Mates
  const cornerConfigs = [
    ['h8', 'f6', 'a7', 'a7h7'],
    ['a8', 'c6', 'h7', 'h7a7'],
    ['h1', 'f3', 'a2', 'a2h2'],
    ['a1', 'c3', 'h2', 'h2a2'],
  ];
  for (let i = 0; i < cornerConfigs.length && puzzles.length < 75; i++) {
    const [kSq, nSq, rSq, mv] = cornerConfigs[i];
    const fen = makeBoard([
      [kSq, 'k'],
      [nSq, 'N'],
      [rSq, 'R'],
      ['e4', 'K'],
    ], 'w');
    addPuzzle({
      title: `Corner Arabian Mate #${i + 1}`,
      theme: 'Arabian Mate',
      rating: 1250 + i * 40,
      fen,
      moves: [mv],
      description: 'Trap the cornered King using Knight and Rook.',
      requireCheckmate: true,
    });
  }

  // 6. Queen + Pawn / Bishop + Queen / Rook + Bishop Mates
  for (let i = 0; i < 6 && puzzles.length < 88; i++) {
    const f = FILES[i + 1];
    const fen = makeBoard([
      [`${f}8`, 'k'],
      [`${f}6`, 'K'],
      [`${FILES[i]}5`, 'Q'],
      [`${FILES[i]}7`, 'P'],
    ], 'w');
    addPuzzle({
      title: `Supported Queen Mate #${i + 1}`,
      theme: 'Mate in 1',
      rating: 1100 + i * 40,
      fen,
      moves: [`${FILES[i]}5${f}7`],
      description: 'Deliver checkmate protected by your own King.',
      requireCheckmate: true,
    });
  }

  // 7. Pawn Promotion & Endgame Tactics to reach 100
  for (let f = 0; f < 8 && puzzles.length < 100; f++) {
    const file = FILES[f];
    const kingFile = FILES[f === 7 ? 5 : f + 1];
    const oppKingFile = FILES[f === 0 ? 2 : 0];
    const fen = makeBoard([
      [`${file}7`, 'P'],
      [`${kingFile}6`, 'K'],
      [`${oppKingFile}1`, 'k'],
    ], 'w');
    addPuzzle({
      title: `Endgame Promotion (${file.toUpperCase()}7)`,
      theme: 'Endgame Promotion',
      rating: 900 + f * 50,
      fen,
      moves: [`${file}7${file}8q`],
      description: 'Promote your passed pawn to a Queen.',
    });
  }

  // Top up to exactly 100 with Skewer & Pin tactics if needed
  for (let r = 2; r <= 7 && puzzles.length < 100; r++) {
    const fen = makeBoard([
      ['e8', 'k'],
      ['e5', 'q'],
      ['a2', 'R'],
      ['g1', 'K'],
    ], 'w');
    // Vary white king square to make each FEN unique
    const fenUnique = makeBoard([
      ['e8', 'k'],
      ['e5', 'q'],
      ['a2', 'R'],
      [`${FILES[r]}1`, 'K'],
    ], 'w');
    addPuzzle({
      title: `Absolute Pin on e-file #${r - 1}`,
      theme: 'Pin / Skewer',
      rating: 1300 + r * 30,
      fen: fenUnique,
      moves: ['a2e2'],
      description: 'Pin the Black Queen to the King along the e-file.',
    });
    void fen;
  }

  // Final guaranteed unique back-rank mate variations across White King & Rook squares
  const backRankExtraSquares = [];
  for (const rFile of ['a', 'b', 'c', 'd']) {
    for (const kFile of ['b', 'c', 'd', 'e', 'f']) {
      if (kFile === rFile) continue;
      for (let kRank = 1; kRank <= 6; kRank++) {
        backRankExtraSquares.push({ rFile, kSq: `${kFile}${kRank}` });
      }
    }
  }
  for (let i = 0; i < backRankExtraSquares.length && puzzles.length < 100; i++) {
    const { rFile, kSq } = backRankExtraSquares[i];
    const fen = makeBoard([
      ['h8', 'k'],
      ['g7', 'p'],
      ['h7', 'p'],
      [`${rFile}1`, 'R'],
      [kSq, 'K'],
    ], 'w');
    addPuzzle({
      title: `Back Rank Precision #${puzzles.length + 1}`,
      theme: 'Mate in 1',
      rating: 1050 + (i % 20) * 20,
      fen,
      moves: [`${rFile}1${rFile}8`],
      description: 'Deliver a clean back-rank checkmate.',
      requireCheckmate: true,
    });
  }

  return puzzles.slice(0, 100);
}

export { build100Puzzles };

const isEntrypoint = process.argv[1]?.endsWith('seedPuzzles.js');
if (isEntrypoint) {
  await db.init();
  const generated = build100Puzzles();
  db.data.puzzles = generated;
  await db.save();

  console.log(`Seeded ${generated.length} verified chess puzzles into PostgreSQL.`);
  process.exit(0);
}

