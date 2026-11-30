import { Router } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { db } from '../store/db.js';
import { optionalAuth, requireAuth } from '../middleware/auth.js';
import { optionalEntitlement } from '../middleware/entitlements.js';
import { calculateGlicko2, DEFAULT_GLICKO2 } from '../engines/glicko2.js';

const router = Router();

async function ensurePuzzlesLoaded() {
  if (db.data.puzzles.length === 0) {
    await db.reload();
  }
}

router.get('/', async (req, res) => {
  await ensurePuzzlesLoaded();
  const { theme, minRating, maxRating, limit = 100 } = req.query;
  let puzzles = [...db.data.puzzles];
  if (theme) {
    const t = String(theme).toLowerCase();
    puzzles = puzzles.filter((p) => p.theme.toLowerCase().includes(t));
  }
  if (minRating) puzzles = puzzles.filter((p) => p.rating >= Number(minRating));
  if (maxRating) puzzles = puzzles.filter((p) => p.rating <= Number(maxRating));
  res.json({ puzzles: puzzles.slice(0, Math.min(200, Number(limit) || 100)) });
});

router.get('/themes', async (_req, res) => {
  await ensurePuzzlesLoaded();
  const counts = new Map();
  for (const p of db.data.puzzles) {
    counts.set(p.theme, (counts.get(p.theme) || 0) + 1);
  }
  const themes = [...counts.entries()]
    .map(([theme, count]) => ({ theme, count }))
    .sort((a, b) => b.count - a.count);
  res.json({ themes });
});

router.get('/daily', async (_req, res) => {
  await ensurePuzzlesLoaded();
  const daily = db.data.puzzles.find((p) => p.isDaily) || db.data.puzzles[0] || null;
  if (!daily) return res.status(404).json({ error: 'No puzzles seeded in database' });
  res.json({ puzzle: daily });
});

router.get('/next', optionalAuth, async (req, res) => {
  await ensurePuzzlesLoaded();
  if (db.data.puzzles.length === 0) {
    return res.status(404).json({ error: 'No puzzles seeded in database' });
  }
  const targetRating = Number(req.query.rating || req.user?.ratings?.puzzle || 1200);
  const excludeId = req.query.excludeId;
  const theme = typeof req.query.theme === 'string' ? req.query.theme.trim().toLowerCase() : '';

  let pool = db.data.puzzles.filter((p) => p.id !== excludeId);
  if (theme) {
    const themed = pool.filter((p) => p.theme.toLowerCase().includes(theme));
    if (themed.length > 0) pool = themed;
  }

  const candidates = pool.length ? [...pool] : [...db.data.puzzles];
  candidates.sort((a, b) => Math.abs(a.rating - targetRating) - Math.abs(b.rating - targetRating));
  const top = candidates.slice(0, Math.min(5, candidates.length));
  const chosen = top[Math.floor(Math.random() * top.length)];
  res.json({ puzzle: chosen });
});

router.get('/history', requireAuth, async (req, res) => {
  const r = await db.query(
    `SELECT pa.*, p.title, p.theme, p.rating AS puzzle_rating
     FROM puzzle_attempts pa
     LEFT JOIN puzzles p ON p.id = pa.puzzle_id
     WHERE pa.user_id = $1
     ORDER BY pa.created_at DESC
     LIMIT 100`,
    [req.user.id],
  );
  const total = r.rows.length;
  const solved = r.rows.filter((x) => x.is_correct).length;
  res.json({
    attempts: r.rows,
    summary: {
      total,
      solved,
      accuracy: total ? Number(((solved / total) * 100).toFixed(1)) : 0,
    },
  });
});

router.post('/rush/start', optionalAuth, optionalEntitlement('puzzleRushLimit'), async (req, res) => {
  await ensurePuzzlesLoaded();
  const mode = ['3min', '5min', 'survival'].includes(req.body?.mode) ? req.body.mode : '3min';
  const sorted = [...db.data.puzzles].sort((a, b) => a.rating - b.rating);
  const sessionId = `rush-${uuidv4().slice(0, 8)}`;

  res.json({
    sessionId,
    mode,
    durationSeconds: mode === '3min' ? 180 : mode === '5min' ? 300 : 0,
    maxMistakes: 3,
    puzzles: sorted.slice(0, 40),
    entitlement: req.entitlement,
  });
});

router.post('/rush/finish', requireAuth, async (req, res) => {
  const { mode = '3min', score = 0, mistakes = 0, durationSeconds = 0 } = req.body || {};
  const entry = {
    id: `rush-${uuidv4().slice(0, 8)}`,
    userId: req.user.id,
    mode,
    score: Math.max(0, Number(score) || 0),
    mistakes: Math.max(0, Number(mistakes) || 0),
    durationSeconds: Math.max(0, Number(durationSeconds) || 0),
    completedAt: new Date().toISOString(),
  };

  await db.query(
    `INSERT INTO puzzle_rush_sessions (id, user_id, mode, score, mistakes, duration_seconds, completed_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7)`,
    [entry.id, entry.userId, entry.mode, entry.score, entry.mistakes, entry.durationSeconds, entry.completedAt],
  );

  res.status(201).json({ session: entry });
});

router.get('/rush/leaderboard', async (req, res) => {
  const mode = ['3min', '5min', 'survival'].includes(req.query.mode) ? req.query.mode : '3min';
  const r = await db.query(
    `SELECT prs.user_id, u.username, u.avatar, MAX(prs.score)::int AS high_score
     FROM puzzle_rush_sessions prs
     JOIN users u ON u.id = prs.user_id
     WHERE prs.mode = $1
     GROUP BY prs.user_id, u.username, u.avatar
     ORDER BY high_score DESC
     LIMIT 25`,
    [mode],
  );
  res.json({ mode, leaderboard: r.rows });
});

router.post('/:id/attempt', optionalAuth, async (req, res) => {
  await ensurePuzzlesLoaded();
  const puzzle = db.data.puzzles.find((p) => p.id === req.params.id);
  if (!puzzle) return res.status(404).json({ error: 'Puzzle not found' });

  const { solved = false, submittedMoves = [], timeTakenMs = 0 } = req.body || {};
  const ratingBefore = req.user?.ratings?.puzzle || 1200;
  let newPuzzleRating = ratingBefore;

  if (req.user) {
    req.user.glicko2 = req.user.glicko2 || {};
    const prev = {
      rating: ratingBefore,
      rd: req.user.glicko2.puzzle?.rd ?? DEFAULT_GLICKO2.rd,
      volatility: req.user.glicko2.puzzle?.volatility ?? DEFAULT_GLICKO2.volatility,
    };
    const gRes = calculateGlicko2(prev, { rating: puzzle.rating || 1200, rd: 150 }, solved ? 1 : 0);
    newPuzzleRating = gRes.white.rating;
    req.user.ratings.puzzle = newPuzzleRating;
    req.user.glicko2.puzzle = { rd: gRes.white.rd, volatility: gRes.white.volatility };
    if (solved) req.user.stats.puzzlesSolved += 1;
    await db.save();

    await db.query(
      `INSERT INTO puzzle_attempts (id, puzzle_id, user_id, submitted_moves, is_correct, time_taken_ms, rating_before, rating_after)
       VALUES ($1,$2,$3,$4::jsonb,$5,$6,$7,$8)`,
      [
        `pa-${uuidv4().slice(0, 8)}`,
        puzzle.id,
        req.user.id,
        JSON.stringify(Array.isArray(submittedMoves) ? submittedMoves : []),
        Boolean(solved),
        Math.max(0, Number(timeTakenMs) || 0),
        ratingBefore,
        newPuzzleRating,
      ],
    );
  }

  res.json({
    solved: Boolean(solved),
    ratingBefore,
    puzzleRating: newPuzzleRating,
    delta: newPuzzleRating - ratingBefore,
    solution: puzzle.moves,
  });
});

export default router;
