import http from 'node:http';
import express from 'express';
import cors from 'cors';
import { Server } from 'socket.io';
import { CONFIG } from './config.js';
import { db } from './store/db.js';
import { isSubscriptionEnforced } from './middleware/entitlements.js';
import authRoutes from './routes/auth.js';
import gamesRoutes from './routes/games.js';
import puzzlesRoutes from './routes/puzzles.js';
import usersRoutes from './routes/users.js';
import analysisRoutes from './routes/analysis.js';
import learnRoutes from './routes/learn.js';
import socialRoutes from './routes/social.js';
import tournamentsRoutes from './routes/tournaments.js';
import notificationsRoutes from './routes/notifications.js';
import billingRoutes from './routes/billing.js';
import { createAdminRouter } from './routes/admin.js';
import { setupSocketServer } from './socket/matchmaking.js';

export function buildApiCatalog() {
  return {
    service: 'playchessonline-server',
    version: '2.2.0',
    subscriptionModel: isSubscriptionEnforced() ? 'enforced' : 'optional',
    endpoints: {
      health: ['GET /health', 'GET /api'],
      auth: [
        'GET /api/auth/providers',
        'POST /api/auth/register',
        'POST /api/auth/login',
        'POST /api/auth/guest',
        'POST /api/auth/google',
        'POST /api/auth/firebase',
        'POST /api/auth/oauth',
        'POST /api/auth/refresh',
        'POST /api/auth/logout',
        'POST /api/auth/verify-email/request',
        'POST /api/auth/verify-email/confirm',
        'POST /api/auth/password-reset/request',
        'POST /api/auth/password-reset/confirm',
        'GET /api/auth/me',
      ],
      users: [
        'GET /api/users/leaderboard',
        'GET /api/users/search',
        'GET /api/users/me',
        'PATCH /api/users/me',
        'DELETE /api/users/me',
        'POST /api/users/onboarding',
        'GET /api/users/me/sessions',
        'DELETE /api/users/me/sessions/:sessionId',
        'POST /api/users/me/change-password',
        'POST /api/users/me/2fa/toggle',
        'GET /api/users/me/insights',
        'GET /api/users/:id/insights',
        'GET /api/users/:id',
        'POST /api/users/reports',
      ],
      games: [
        'GET /api/games/bots',
        'GET /api/games/time-controls',
        'GET /api/games/openings/explorer',
        'GET /api/games',
        'GET /api/games/:id',
        'GET /api/games/:id/pgn',
        'POST /api/games/bot-move',
        'POST /api/games/save',
        'POST /api/games/analyze',
        'POST /api/games/evaluate',
      ],
      analysis: [
        'POST /api/analysis/jobs',
        'GET /api/analysis/jobs/:jobId',
        'POST /api/analysis/jobs/:jobId/cancel',
        'POST /api/analysis/games/:gameId/review',
        'GET /api/analysis/games/:gameId',
        'POST /api/analysis/mistake-retry',
        'POST /api/analysis/validate-fen',
        'GET /api/analysis/opening-explorer',
        'GET /api/analysis/saved',
        'POST /api/analysis/saved',
        'DELETE /api/analysis/saved/:id',
        'POST /api/analysis/coach',
      ],
      puzzles: [
        'GET /api/puzzles',
        'GET /api/puzzles/themes',
        'GET /api/puzzles/daily',
        'GET /api/puzzles/next',
        'GET /api/puzzles/history',
        'POST /api/puzzles/:id/attempt',
        'POST /api/puzzles/rush/start',
        'POST /api/puzzles/rush/finish',
        'GET /api/puzzles/rush/leaderboard',
      ],
      learn: [
        'GET /api/learn/courses',
        'GET /api/learn/courses/:id',
        'POST /api/learn/courses',
        'POST /api/learn/courses/:id/lessons',
        'POST /api/learn/lessons/:lessonId/verify',
        'POST /api/learn/lessons/:lessonId/complete',
        'GET /api/learn/progress',
        'GET /api/learn/practice',
      ],
      social: [
        'GET /api/social/friends',
        'POST /api/social/friends/request',
        'POST /api/social/friends/:id/accept',
        'POST /api/social/friends/:id/decline',
        'DELETE /api/social/friends/:id',
        'GET /api/social/clubs',
        'GET /api/social/clubs/:id',
        'POST /api/social/clubs',
        'POST /api/social/clubs/:id/join',
        'POST /api/social/clubs/:id/leave',
        'GET /api/social/clubs/:id/discussions',
        'POST /api/social/clubs/:id/discussions',
        'GET /api/social/messages/conversations',
        'GET /api/social/messages/:peerId',
        'POST /api/social/messages',
      ],
      tournaments: [
        'GET /api/tournaments',
        'GET /api/tournaments/:id',
        'GET /api/tournaments/:id/standings',
        'POST /api/tournaments',
        'POST /api/tournaments/:id/register',
        'POST /api/tournaments/:id/withdraw',
        'POST /api/tournaments/:id/start',
        'POST /api/tournaments/:id/next-round',
        'POST /api/tournaments/:id/pairings/:pairingId/result',
      ],
      notifications: [
        'GET /api/notifications',
        'POST /api/notifications/:id/read',
        'POST /api/notifications/read-all',
      ],
      billing: [
        'GET /api/billing/status',
        'GET /api/billing/plans',
        'GET /api/billing/subscription',
        'POST /api/billing/checkout',
        'POST /api/billing/cancel',
        'GET /api/billing/payments',
        'POST /api/billing/webhooks/:provider',
      ],
      admin: [
        'GET /api/admin/stats',
        'GET /api/admin/users',
        'PATCH /api/admin/users/:id',
        'GET /api/admin/games',
        'POST /api/admin/games/:id/terminate',
        'GET /api/admin/puzzles',
        'POST /api/admin/puzzles',
        'PATCH /api/admin/puzzles/:id',
        'DELETE /api/admin/puzzles/:id',
        'GET /api/admin/courses',
        'DELETE /api/admin/courses/:id',
        'GET /api/admin/tournaments',
        'GET /api/admin/reports',
        'PATCH /api/admin/reports/:id',
        'GET /api/admin/moderation-actions',
        'POST /api/admin/anti-cheat/assess',
        'GET /api/admin/billing',
        'GET /api/admin/config',
        'PATCH /api/admin/config',
        'GET /api/admin/audit-logs',
      ],
      socketEvents: {
        clientToServer: [
          'find_match',
          'cancel_match',
          'create_challenge',
          'join_challenge',
          'rejoin_game',
          'make_move',
          'claim_draw',
          'resign',
          'offer_draw',
          'respond_draw',
          'rematch_request',
          'rematch_accept',
          'send_chat',
          'spectate_game',
          'puzzle_battle:find',
          'puzzle_battle:solve',
          'puzzle_battle:cancel',
        ],
        serverToClient: [
          'queue_joined',
          'queue_cancelled',
          'challenge_created',
          'challenge_error',
          'match_found',
          'game_rejoined',
          'rejoin_error',
          'move_made',
          'move_rejected',
          'clock_sync',
          'draw_offered',
          'draw_declined',
          'draw_claim_rejected',
          'rematch_offered',
          'chat_message',
          'spectate_state',
          'opponent_disconnected',
          'game_over',
          'puzzle_battle:queued',
          'puzzle_battle:started',
          'puzzle_battle:score',
          'puzzle_battle:finished',
          'puzzle_battle:cancelled',
        ],
      },
    },
  };
}

export function createApp() {
  const app = express();
  app.set('trust proxy', 1);
  const server = http.createServer(app);
  const io = new Server(server, {
    cors: {
      origin: '*',
      methods: ['GET', 'POST', 'PATCH', 'DELETE'],
    },
  });

  app.use(cors({ origin: CONFIG.CORS_ORIGIN }));
  app.use(express.json({ limit: '2mb' }));

  // Security headers
  app.use((_req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
    next();
  });

  // Lightweight sliding-window rate limiter on auth endpoints
  const authHits = new Map();
  app.use('/api/auth', (req, res, next) => {
    const ip = req.ip || req.socket?.remoteAddress || 'unknown';
    const now = Date.now();
    const windowMs = 60_000;
    const hits = (authHits.get(ip) || []).filter((t) => now - t < windowMs);
    if (hits.length >= 60) {
      return res.status(429).json({ error: 'Too many authentication requests, please try again shortly.' });
    }
    hits.push(now);
    authHits.set(ip, hits);
    next();
  });

  const { liveGames, matchmakingQueue } = setupSocketServer(io);

  app.get('/health', (_req, res) => {
    res.json({
      ok: true,
      service: 'playchessonline-server',
      database: db.isPostgres ? 'postgresql' : 'disconnected',
      subscriptionEnabled: isSubscriptionEnforced(),
      liveGames: liveGames.size,
      queueLength: matchmakingQueue.length,
      timestamp: new Date().toISOString(),
    });
  });

  app.get('/api', (_req, res) => {
    res.json(buildApiCatalog());
  });
  app.get('/api/routes', (_req, res) => {
    res.json(buildApiCatalog());
  });

  app.use('/api/auth', authRoutes);
  app.use('/api/games', gamesRoutes);
  app.use('/api/puzzles', puzzlesRoutes);
  app.use('/api/users', usersRoutes);
  app.use('/api/analysis', analysisRoutes);
  app.use('/api/learn', learnRoutes);
  app.use('/api/social', socialRoutes);
  app.use('/api/tournaments', tournamentsRoutes);
  app.use('/api/notifications', notificationsRoutes);
  app.use('/api/billing', billingRoutes);
  app.use('/api/admin', createAdminRouter(liveGames, matchmakingQueue, io));

  app.use((req, res) => {
    res.status(404).json({ error: `Route not found: ${req.method} ${req.originalUrl}` });
  });

  app.use((err, _req, res, _next) => {
    console.error('Unhandled server error:', err);
    res.status(500).json({ error: err.message || 'Internal server error' });
  });

  return { app, server, io, liveGames, matchmakingQueue };
}

const isEntrypoint = process.argv[1]?.endsWith('src/index.js') || process.argv[1]?.endsWith('index.js');
if (isEntrypoint) {
  const { server } = createApp();
  await db.init();
  console.log('Database initialized (PostgreSQL)');

  server.listen(CONFIG.PORT, '0.0.0.0', () => {
    console.log(`PlayChessOnline Server running on http://0.0.0.0:${CONFIG.PORT}`);
  });
}
