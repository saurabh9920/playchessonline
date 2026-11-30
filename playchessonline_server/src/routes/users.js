import { Router } from 'express';
import bcrypt from 'bcryptjs';
import { v4 as uuidv4 } from 'uuid';
import { db } from '../store/db.js';
import { requireAuth } from '../middleware/auth.js';
import {
  validateBody,
  validateOnboardingBody,
  validateProfilePatchBody,
} from '../validation/schemas.js';

const router = Router();

const EXPERIENCE_CALIBRATION = {
  beginner: 600,
  casual: 900,
  intermediate: 1200,
  advanced: 1550,
  expert: 1900,
};

async function computeUserInsights(user) {
  const userGames = db.data.games.filter(
    (g) => g.whiteId === user.id || g.blackId === user.id,
  );

  const byColor = {
    white: { games: 0, wins: 0, draws: 0, losses: 0 },
    black: { games: 0, wins: 0, draws: 0, losses: 0 },
  };
  const openingsMap = new Map();

  for (const g of userGames) {
    const color = g.whiteId === user.id ? 'white' : 'black';
    byColor[color].games += 1;

    const isWin = g.winner === color;
    const isDraw = !g.winner;
    if (isWin) byColor[color].wins += 1;
    else if (isDraw) byColor[color].draws += 1;
    else byColor[color].losses += 1;

    const opening = g.openingName || 'Unclassified Opening';
    const stat = openingsMap.get(opening) || {
      opening,
      eco: g.openingEco || 'A00',
      games: 0,
      wins: 0,
      draws: 0,
      losses: 0,
    };
    stat.games += 1;
    if (isWin) stat.wins += 1;
    else if (isDraw) stat.draws += 1;
    else stat.losses += 1;
    openingsMap.set(opening, stat);
  }

  const rh = await db.query(
    `SELECT game_id, rating_type, old_rating, new_rating, rating_deviation, delta, created_at
     FROM rating_history WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`,
    [user.id],
  );
  const ratingHistory = rh.rows;

  const pa = await db.query(
    `SELECT p.theme, COUNT(*)::int AS attempts,
            SUM(CASE WHEN pa.is_correct THEN 1 ELSE 0 END)::int AS correct
     FROM puzzle_attempts pa
     LEFT JOIN puzzles p ON p.id = pa.puzzle_id
     WHERE pa.user_id = $1
     GROUP BY p.theme`,
    [user.id],
  );
  const totalAttempts = pa.rows.reduce((s, r) => s + r.attempts, 0);
  const totalCorrect = pa.rows.reduce((s, r) => s + r.correct, 0);
  const puzzleStats = {
    attempts: totalAttempts,
    correct: totalCorrect,
    accuracy: totalAttempts ? Number(((totalCorrect / totalAttempts) * 100).toFixed(1)) : 0,
    byTheme: pa.rows.map((r) => ({
      theme: r.theme || 'General',
      attempts: r.attempts,
      correct: r.correct,
      accuracy: r.attempts ? Number(((r.correct / r.attempts) * 100).toFixed(1)) : 0,
    })),
  };

  const totalGames = userGames.length;
  const totalWins = byColor.white.wins + byColor.black.wins;

  return {
    ratings: user.ratings,
    glicko2: user.glicko2 || {},
    summary: {
      totalGames,
      winRate: totalGames ? Number(((totalWins / totalGames) * 100).toFixed(1)) : 0,
      byColor,
    },
    ratingHistory,
    openings: [...openingsMap.values()].sort((a, b) => b.games - a.games).slice(0, 15),
    tacticalWeaknesses: puzzleStats,
  };
}

router.get('/leaderboard', (req, res) => {
  const category = ['bullet', 'blitz', 'rapid', 'classical', 'daily', 'puzzle'].includes(req.query.category)
    ? req.query.category
    : 'rapid';

  const players = db.data.users
    .filter((u) => !u.banned && !u.deletedAt && u.role !== 'guest')
    .map((u) => db.sanitizeUser(u))
    .sort((a, b) => (b.ratings?.[category] || 1200) - (a.ratings?.[category] || 1200))
    .slice(0, 50);

  res.json({ category, players });
});

router.get('/search', (req, res) => {
  const q = String(req.query.q || '').trim().toLowerCase();
  if (!q) return res.json({ users: [] });

  const users = db.data.users
    .filter((u) => !u.banned && !u.deletedAt && u.role !== 'guest' && u.username.toLowerCase().includes(q))
    .slice(0, 25)
    .map((u) => db.sanitizeUser(u));

  res.json({ users });
});

router.get('/me', requireAuth, (req, res) => {
  res.json({ user: db.sanitizeUser(req.user) });
});

router.patch('/me', requireAuth, validateBody(validateProfilePatchBody), async (req, res) => {
  const updates = req.validatedBody;
  if (updates.bio !== undefined) req.user.bio = updates.bio;
  if (updates.avatar !== undefined) req.user.avatar = updates.avatar;
  if (updates.country !== undefined) req.user.country = updates.country;
  if (updates.preferredLanguage !== undefined) req.user.preferredLanguage = updates.preferredLanguage;
  if (updates.preferences !== undefined) {
    req.user.preferences = { ...(req.user.preferences || {}), ...updates.preferences };
  }
  await db.save();
  res.json({ user: db.sanitizeUser(req.user) });
});

router.delete('/me', requireAuth, async (req, res) => {
  req.user.deletedAt = new Date().toISOString();
  await db.query('UPDATE users SET deleted_at = NOW() WHERE id = $1', [req.user.id]);
  await db.query('UPDATE user_sessions SET revoked_at = NOW() WHERE user_id = $1', [req.user.id]);
  res.json({ ok: true });
});

router.post('/onboarding', requireAuth, validateBody(validateOnboardingBody), async (req, res) => {
  const {
    experienceLevel,
    goals,
    preferredTimeControl,
    country,
    preferredLanguage,
    bio,
    avatar,
  } = req.validatedBody;

  const alreadyCompleted = Boolean(req.user.onboarding?.completedAt);
  req.user.experienceLevel = experienceLevel;
  if (country) req.user.country = country;
  if (preferredLanguage) req.user.preferredLanguage = preferredLanguage;
  if (bio !== undefined) req.user.bio = bio;
  if (avatar) req.user.avatar = avatar;

  // Calibrate initial provisional ratings only on first onboarding completion
  if (!alreadyCompleted && (req.user.stats?.wins || 0) === 0 && (req.user.stats?.losses || 0) === 0) {
    const baseRating = EXPERIENCE_CALIBRATION[experienceLevel] || 1200;
    req.user.ratings = {
      bullet: baseRating,
      blitz: baseRating,
      rapid: baseRating,
      classical: baseRating,
      puzzle: baseRating,
    };
  }

  req.user.onboarding = {
    experienceLevel,
    goals,
    preferredTimeControl,
    completedAt: new Date().toISOString(),
  };

  await db.save();
  res.json({ user: db.sanitizeUser(req.user) });
});

router.get('/me/sessions', requireAuth, async (req, res) => {
  const result = await db.query(
    `SELECT id, device_info, expires_at, revoked_at, created_at
     FROM user_sessions WHERE user_id = $1 ORDER BY created_at DESC LIMIT 20`,
    [req.user.id],
  );
  res.json({ sessions: result.rows });
});

router.delete('/me/sessions/:sessionId', requireAuth, async (req, res) => {
  await db.query(
    'UPDATE user_sessions SET revoked_at = NOW() WHERE id = $1 AND user_id = $2',
    [req.params.sessionId, req.user.id],
  );
  res.json({ ok: true });
});

router.post('/me/change-password', requireAuth, async (req, res) => {
  const { currentPassword, newPassword } = req.body || {};
  if (!newPassword || String(newPassword).length < 6) {
    return res.status(400).json({ error: 'newPassword must be at least 6 characters' });
  }
  if (req.user.passwordHash && !bcrypt.compareSync(String(currentPassword || ''), req.user.passwordHash)) {
    return res.status(401).json({ error: 'Current password is incorrect' });
  }
  req.user.passwordHash = bcrypt.hashSync(String(newPassword), 10);
  await db.save();
  res.json({ ok: true });
});

router.post('/me/2fa/toggle', requireAuth, async (req, res) => {
  const { enabled } = req.body || {};
  req.user.twoFactorEnabled = typeof enabled === 'boolean' ? enabled : !req.user.twoFactorEnabled;
  await db.save();
  res.json({ twoFactorEnabled: req.user.twoFactorEnabled });
});

router.get('/me/insights', requireAuth, async (req, res) => {
  const insights = await computeUserInsights(req.user);
  res.json({ insights });
});

router.get('/:id/insights', async (req, res) => {
  const user = db.data.users.find((u) => u.id === req.params.id && !u.deletedAt);
  if (!user) return res.status(404).json({ error: 'User not found' });
  const insights = await computeUserInsights(user);
  res.json({ insights });
});

router.get('/:id', (req, res) => {
  const user = db.data.users.find((u) => u.id === req.params.id && !u.deletedAt);
  if (!user) return res.status(404).json({ error: 'User not found' });
  const recentGames = db.data.games
    .filter((g) => g.whiteId === user.id || g.blackId === user.id)
    .slice(0, 20);
  res.json({ user: db.sanitizeUser(user), recentGames });
});

router.post('/reports', requireAuth, async (req, res) => {
  const { targetUserId, gameId = null, reportType = 'conduct', reason } = req.body || {};
  if (!targetUserId || !reason) {
    return res.status(400).json({ error: 'targetUserId and reason are required' });
  }
  const target = db.data.users.find((u) => u.id === targetUserId && !u.deletedAt);
  if (!target) return res.status(404).json({ error: 'Target user not found' });

  const report = {
    id: uuidv4(),
    reporterId: req.user.id,
    reporterUsername: req.user.username,
    targetUserId: target.id,
    targetUsername: target.username,
    gameId,
    reportType,
    reason: String(reason).slice(0, 1000),
    status: 'open',
    createdAt: new Date().toISOString(),
  };

  db.data.reports.unshift(report);
  await db.save();
  res.status(201).json({ report });
});

export default router;
