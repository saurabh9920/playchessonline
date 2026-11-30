import { Router } from 'express';
import { Chess } from 'chess.js';
import { v4 as uuidv4 } from 'uuid';
import { CONFIG } from '../config.js';
import { db } from '../store/db.js';
import { optionalAuth } from '../middleware/auth.js';
import { analyzeGame, findBestMove } from '../engines/chessEngine.js';
import { detectOpening, queryOpeningExplorer } from '../engines/openingBook.js';

const router = Router();

router.get('/bots', (_req, res) => {
  res.json({ bots: CONFIG.BOTS });
});

router.get('/time-controls', (_req, res) => {
  res.json({ timeControls: CONFIG.TIME_CONTROLS });
});

router.get('/openings/explorer', (req, res) => {
  const movesParam = typeof req.query.moves === 'string' ? req.query.moves.trim() : '';
  const moves = movesParam ? movesParam.split(',').map((s) => s.trim()).filter(Boolean) : [];
  const fen = typeof req.query.fen === 'string' && req.query.fen.trim() ? req.query.fen.trim() : null;
  try {
    const explorer = queryOpeningExplorer({ moves, fen, games: db.data.games });
    res.json(explorer);
  } catch (err) {
    res.status(400).json({ error: `Invalid opening explorer query: ${err.message}` });
  }
});

router.get('/', optionalAuth, (req, res) => {
  const { userId, category, result, rated, isBotGame, search, limit = 30, offset = 0 } = req.query;
  let games = [...db.data.games];

  if (userId) {
    games = games.filter((g) => g.whiteId === userId || g.blackId === userId);
  }
  if (category) {
    games = games.filter((g) => g.category === category);
  }
  if (result) {
    games = games.filter((g) => g.result === result);
  }
  if (rated !== undefined) {
    const wantRated = rated === 'true';
    games = games.filter((g) => Boolean(g.rated) === wantRated);
  }
  if (isBotGame !== undefined) {
    const wantBot = isBotGame === 'true';
    games = games.filter((g) => Boolean(g.isBotGame) === wantBot);
  }
  if (search) {
    const q = String(search).toLowerCase();
    games = games.filter(
      (g) =>
        g.whiteUsername?.toLowerCase().includes(q) ||
        g.blackUsername?.toLowerCase().includes(q) ||
        g.openingName?.toLowerCase().includes(q),
    );
  }

  games.sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt));
  const total = games.length;
  const start = Math.max(0, Number(offset) || 0);
  const count = Math.min(100, Math.max(1, Number(limit) || 30));
  res.json({ games: games.slice(start, start + count), total, offset: start, limit: count });
});

router.get('/:id', async (req, res) => {
  const game = db.data.games.find((g) => g.id === req.params.id);
  if (!game) return res.status(404).json({ error: 'Game not found' });

  const mRes = await db.query(
    'SELECT ply, move_number, player_color, uci, san, fen_before, fen_after, clock_remaining_ms FROM game_moves WHERE game_id = $1 ORDER BY ply ASC',
    [game.id],
  ).catch(() => ({ rows: [] }));
  const moveDetails = mRes.rows;

  res.json({ game, moveDetails });
});

router.get('/:id/pgn', (req, res) => {
  const game = db.data.games.find((g) => g.id === req.params.id);
  if (!game) return res.status(404).json({ error: 'Game not found' });

  const headers = [
    `[Event "PlayChessOnline ${game.category || 'rapid'}"]`,
    `[Site "PlayChessOnline"]`,
    `[Date "${(game.createdAt || new Date().toISOString()).slice(0, 10).replace(/-/g, '.')}"]`,
    `[White "${game.whiteUsername}"]`,
    `[Black "${game.blackUsername}"]`,
    `[Result "${game.result || '*'}"]`,
    `[TimeControl "${game.timeControl || '10+0'}"]`,
    game.openingEco ? `[ECO "${game.openingEco}"]` : null,
    game.openingName ? `[Opening "${game.openingName}"]` : null,
  ]
    .filter(Boolean)
    .join('\n');

  const pgnBody = game.pgn || (Array.isArray(game.moves) ? game.moves.join(' ') : '');
  res.setHeader('Content-Type', 'application/x-chess-pgn');
  res.send(`${headers}\n\n${pgnBody} ${game.result || '*'}\n`);
});

router.post('/bot-move', (req, res) => {
  const { fen, botId = 'bot-elena', depth, randomness } = req.body || {};
  if (!fen) return res.status(400).json({ error: 'fen is required' });

  const bot = CONFIG.BOTS.find((b) => b.id === botId) || CONFIG.BOTS[1];
  try {
    const result = findBestMove(
      fen,
      depth !== undefined ? Number(depth) : bot.depth,
      randomness !== undefined ? Number(randomness) : bot.randomness,
    );
    if (!result) return res.json({ gameOver: true, move: null });

    const chess = new Chess(fen);
    chess.move(result.move);

    res.json({
      move: {
        from: result.move.from,
        to: result.move.to,
        promotion: result.move.promotion,
        san: result.move.san,
        uci: `${result.move.from}${result.move.to}${result.move.promotion || ''}`,
      },
      fen: chess.fen(),
      evalCp: result.evalCp,
      isCheckmate: chess.isCheckmate(),
      isDraw: chess.isDraw(),
      isGameOver: chess.isGameOver(),
    });
  } catch (err) {
    res.status(400).json({ error: `Invalid FEN or position: ${err.message}` });
  }
});

router.post('/save', optionalAuth, async (req, res) => {
  const {
    whiteUsername = 'White',
    blackUsername = 'Black',
    whiteId = req.user?.id || 'local-white',
    blackId = 'local-black',
    whiteRating = 1200,
    blackRating = 1200,
    timeControl = '10+0',
    category = 'rapid',
    rated = false,
    isBotGame = false,
    result = '*',
    termination = 'completed',
    winner = null,
    pgn = '',
    fen = new Chess().fen(),
    moves = [],
  } = req.body || {};

  // Validate PGN/FEN deterministically with chess.js when provided
  let verifiedMoves = Array.isArray(moves) ? moves : [];
  let moveRows = [];
  if (pgn) {
    try {
      const c = new Chess();
      c.loadPgn(pgn);
      const verbose = c.history({ verbose: true });
      verifiedMoves = verbose.map((m) => m.san);
      const replay = new Chess();
      moveRows = verbose.map((m, idx) => {
        const fenBefore = replay.fen();
        replay.move(m);
        return {
          ply: idx + 1,
          moveNumber: Math.floor(idx / 2) + 1,
          playerColor: m.color === 'w' ? 'white' : 'black',
          uci: `${m.from}${m.to}${m.promotion || ''}`,
          san: m.san,
          fenBefore,
          fenAfter: replay.fen(),
        };
      });
    } catch (err) {
      return res.status(400).json({ error: `Invalid PGN: ${err.message}` });
    }
  } else {
    try {
      new Chess(fen);
    } catch (err) {
      return res.status(400).json({ error: `Invalid FEN: ${err.message}` });
    }
  }

  const opening = detectOpening(verifiedMoves);
  const game = {
    id: `game-${uuidv4().slice(0, 8)}`,
    whiteId,
    whiteUsername,
    whiteRating,
    blackId,
    blackUsername,
    blackRating,
    timeControl,
    category,
    rated: Boolean(rated) && !isBotGame,
    isBotGame: Boolean(isBotGame),
    status: 'completed',
    result,
    termination,
    winner,
    initialFen: new Chess().fen(),
    pgn,
    fen,
    openingEco: opening.eco,
    openingName: opening.name,
    moves: verifiedMoves,
    currentVersion: verifiedMoves.length,
    createdAt: new Date().toISOString(),
    completedAt: new Date().toISOString(),
  };

  db.data.games.unshift(game);
  await db.save();

  if (moveRows.length > 0) {
    for (const m of moveRows) {
      await db.query(
        `INSERT INTO game_moves (id, game_id, ply, move_number, player_color, uci, san, fen_before, fen_after)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) ON CONFLICT (game_id, ply) DO NOTHING`,
        [`gm-${uuidv4().slice(0, 8)}`, game.id, m.ply, m.moveNumber, m.playerColor, m.uci, m.san, m.fenBefore, m.fenAfter],
      ).catch(() => {});
    }
  }

  res.status(201).json({ game });
});

router.post('/analyze', (req, res) => {
  const { pgn, fen, depth = 2 } = req.body || {};
  if (!pgn && !fen) {
    return res.status(400).json({ error: 'Provide either pgn or fen to analyze' });
  }
  try {
    const result = analyzeGame({ pgn, fen, depth: Math.min(3, Math.max(1, Number(depth))) });
    res.json(result);
  } catch (err) {
    res.status(400).json({ error: `Failed to analyze game: ${err.message}` });
  }
});

router.post('/evaluate', (req, res) => {
  const { fen, depth = 2 } = req.body || {};
  if (!fen) return res.status(400).json({ error: 'fen is required' });
  try {
    const result = findBestMove(fen, Math.min(3, Math.max(1, Number(depth))), 0);
    res.json({
      evalCp: result?.evalCp ?? 0,
      bestMove: result?.move
        ? {
            from: result.move.from,
            to: result.move.to,
            san: result.move.san,
            uci: `${result.move.from}${result.move.to}${result.move.promotion || ''}`,
          }
        : null,
      topLines: result?.topLines || [],
    });
  } catch (err) {
    res.status(400).json({ error: `Invalid FEN: ${err.message}` });
  }
});

export default router;
