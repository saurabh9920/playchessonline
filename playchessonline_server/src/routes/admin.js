import { Router } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { db } from '../store/db.js';
import { requireAdmin, requireRole, STAFF_ROLES } from '../middleware/auth.js';
import { assessFairPlay } from '../services/antiCheatService.js';

export function createAdminRouter(liveGamesRef, matchmakingQueueRef, io) {
  const router = Router();
  router.use(requireRole(...STAFF_ROLES));
  router.use(async (req, _res, next) => {
    if (req.method === 'GET') {
      await db.reload();
    }
    next();
  });

  router.get('/stats', (_req, res) => {
    const activeUsers = db.data.users.filter((u) => !u.deletedAt);
    const totalUsers = activeUsers.length;
    const activePlayers = activeUsers.filter((u) => !u.banned && u.role !== 'guest').length;
    const bannedUsers = activeUsers.filter((u) => u.banned).length;
    const totalGames = db.data.games.length;
    const liveGamesCount = liveGamesRef.size;
    const queueCount = matchmakingQueueRef.length;
    const totalPuzzles = db.data.puzzles.length;
    const openReports = db.data.reports.filter((r) => r.status === 'open').length;

    const avgRapidElo = Math.round(
      activeUsers.reduce((acc, u) => acc + (u.ratings?.rapid || 1200), 0) / Math.max(1, totalUsers),
    );

    res.json({
      totalUsers,
      activePlayers,
      bannedUsers,
      totalGames,
      liveGamesCount,
      queueCount,
      totalPuzzles,
      openReports,
      avgRapidElo,
      subscriptionEnabled: Boolean(db.data.platformConfig?.subscriptionEnabled),
    });
  });

  router.get('/users', (_req, res) => {
    res.json({ users: db.data.users.filter((u) => !u.deletedAt).map((u) => db.sanitizeUser(u)) });
  });

  router.patch('/users/:id', requireAdmin, async (req, res) => {
    const user = db.data.users.find((u) => u.id === req.params.id && !u.deletedAt);
    if (!user) return res.status(404).json({ error: 'User not found' });

    const { banned, role, ratings, reason = '' } = req.body || {};
    const validRoles = ['player', 'guest', ...STAFF_ROLES];

    if (typeof banned === 'boolean') {
      user.banned = banned;
      await db.query(
        `INSERT INTO moderation_actions (id, moderator_id, target_user_id, action_type, reason)
         VALUES ($1,$2,$3,$4,$5)`,
        [`mod-${uuidv4().slice(0, 8)}`, req.user.id, user.id, banned ? 'ban' : 'unban', String(reason)],
      ).catch(() => {});
    }
    if (role && validRoles.includes(role)) user.role = role;
    if (ratings && typeof ratings === 'object') {
      user.ratings = { ...user.ratings, ...ratings };
    }

    await db.save();
    await db.logAudit({
      id: `aud-${uuidv4().slice(0, 8)}`,
      actorId: req.user.id,
      action: 'admin_update_user',
      resourceType: 'user',
      resourceId: user.id,
      metadata: { banned, role, ratings },
    });

    res.json({ user: db.sanitizeUser(user) });
  });

  router.get('/games', (_req, res) => {
    const liveGames = Array.from(liveGamesRef.values()).map((g) => ({
      id: g.id,
      whiteUsername: g.white.username,
      whiteRating: g.white.rating,
      blackUsername: g.black.username,
      blackRating: g.black.rating,
      timeControl: g.timeControl,
      movesCount: g.moves.length,
      status: 'live',
      fen: g.chess.fen(),
      createdAt: g.createdAt,
    }));

    const completedGames = db.data.games.slice(0, 100);
    res.json({ liveGames, completedGames });
  });

  router.post('/games/:id/terminate', requireRole('admin', 'super_admin', 'moderator'), async (req, res) => {
    const liveGame = liveGamesRef.get(req.params.id);
    if (!liveGame) return res.status(404).json({ error: 'Live game not found' });

    if (liveGame.timerInterval) clearInterval(liveGame.timerInterval);
    liveGamesRef.delete(liveGame.id);

    io.to(liveGame.id).emit('game_over', {
      gameId: liveGame.id,
      result: '1/2-1/2',
      termination: 'terminated by admin',
      winner: null,
    });

    await db.logAudit({
      id: `aud-${uuidv4().slice(0, 8)}`,
      actorId: req.user.id,
      action: 'terminate_live_game',
      resourceType: 'game',
      resourceId: liveGame.id,
    });

    res.json({ ok: true, gameId: liveGame.id });
  });

  router.get('/puzzles', (_req, res) => {
    res.json({ puzzles: db.data.puzzles });
  });

  router.post('/puzzles', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
    const { title, theme, rating = 1200, fen, moves, description = '', isDaily = false } = req.body || {};
    if (!title || !theme || !fen || !Array.isArray(moves) || moves.length === 0) {
      return res.status(400).json({ error: 'title, theme, fen, and moves[] are required' });
    }

    if (isDaily) {
      db.data.puzzles.forEach((p) => {
        p.isDaily = false;
      });
    }

    const puzzle = {
      id: `puzzle-${uuidv4().slice(0, 8)}`,
      title,
      theme,
      rating: Number(rating),
      fen,
      moves,
      description,
      isDaily: Boolean(isDaily),
    };

    db.data.puzzles.unshift(puzzle);
    await db.save();
    res.status(201).json({ puzzle });
  });

  router.patch('/puzzles/:id', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
    const puzzle = db.data.puzzles.find((p) => p.id === req.params.id);
    if (!puzzle) return res.status(404).json({ error: 'Puzzle not found' });

    const { title, theme, rating, fen, moves, description, isDaily } = req.body || {};
    if (title) puzzle.title = title;
    if (theme) puzzle.theme = theme;
    if (rating !== undefined) puzzle.rating = Number(rating);
    if (fen) puzzle.fen = fen;
    if (Array.isArray(moves) && moves.length) puzzle.moves = moves;
    if (description !== undefined) puzzle.description = description;
    if (typeof isDaily === 'boolean') {
      if (isDaily) db.data.puzzles.forEach((p) => { p.isDaily = false; });
      puzzle.isDaily = isDaily;
    }
    await db.save();
    res.json({ puzzle });
  });

  router.delete('/puzzles/:id', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
    const idx = db.data.puzzles.findIndex((p) => p.id === req.params.id);
    if (idx === -1) return res.status(404).json({ error: 'Puzzle not found' });
    db.data.puzzles.splice(idx, 1);
    await db.save();
    res.json({ ok: true });
  });

  router.get('/courses', async (_req, res) => {
    const r = await db.query('SELECT * FROM courses ORDER BY created_at DESC');
    res.json({ courses: r.rows });
  });

  router.delete('/courses/:id', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
    await db.query('DELETE FROM courses WHERE id = $1', [req.params.id]);
    res.json({ ok: true });
  });

  router.get('/tournaments', async (_req, res) => {
    const r = await db.query('SELECT * FROM tournaments ORDER BY start_at DESC');
    res.json({ tournaments: r.rows });
  });

  router.get('/reports', (_req, res) => {
    res.json({ reports: db.data.reports });
  });

  router.patch('/reports/:id', requireRole('admin', 'super_admin', 'moderator'), async (req, res) => {
    const report = db.data.reports.find((r) => r.id === req.params.id);
    if (!report) return res.status(404).json({ error: 'Report not found' });
    const { status } = req.body || {};
    if (['open', 'resolved', 'dismissed'].includes(status)) {
      report.status = status;
      await db.save();
      await db.logAudit({
        id: `aud-${uuidv4().slice(0, 8)}`,
        actorId: req.user.id,
        action: 'update_report_status',
        resourceType: 'report',
        resourceId: report.id,
        metadata: { status },
      });
    }
    res.json({ report });
  });

  router.get('/moderation-actions', async (_req, res) => {
    const r = await db.query('SELECT * FROM moderation_actions ORDER BY created_at DESC LIMIT 100');
    return res.json({ actions: r.rows });
  });

  router.post('/anti-cheat/assess', (req, res) => {
    const { moves = [] } = req.body || {};
    res.json({ assessment: assessFairPlay(Array.isArray(moves) ? moves : []) });
  });

  router.get('/billing', async (_req, res) => {
    const subs = await db.query('SELECT * FROM subscriptions ORDER BY current_period_start DESC LIMIT 100');
    const totalRevenueMinor = subs.rows.reduce((sum, s) => sum + Number(s.price_minor || 0), 0);
    return res.json({
      subscriptionEnabled: Boolean(db.data.platformConfig?.subscriptionEnabled),
      subscriptions: subs.rows,
      totalRevenueMinor,
    });
  });

  router.get('/config', async (_req, res) => {
    const cfg = await db.query('SELECT key, value FROM platform_config');
    const merged = { ...db.data.platformConfig };
    for (const row of cfg.rows) merged[row.key] = row.value;
    db.data.platformConfig = merged;
    res.json({ config: db.data.platformConfig });
  });

  router.patch('/config', requireAdmin, async (req, res) => {
    const updates = req.body || {};
    db.data.platformConfig = { ...db.data.platformConfig, ...updates };
    for (const [key, value] of Object.entries(updates)) {
      await db.query(
        `INSERT INTO platform_config (key, value, updated_at)
         VALUES ($1, $2::jsonb, NOW())
         ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value, updated_at = NOW()`,
        [key, JSON.stringify(value)],
      );
    }
    await db.logAudit({
      id: `aud-${uuidv4().slice(0, 8)}`,
      actorId: req.user.id,
      action: 'update_platform_config',
      resourceType: 'platform_config',
      metadata: updates,
    });
    res.json({ config: db.data.platformConfig });
  });

  router.get('/audit-logs', async (_req, res) => {
    const logs = await db.query('SELECT * FROM audit_logs ORDER BY created_at DESC LIMIT 100');
    return res.json({ logs: logs.rows });
  });

  return router;
}
