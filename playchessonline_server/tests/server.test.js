import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import http from 'node:http';
import { PassThrough } from 'node:stream';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { Chess } from 'chess.js';
import { calculateElo } from '../src/engines/elo.js';
import { calculateGlicko2 } from '../src/engines/glicko2.js';
import { analyzeGame, evaluateBoard, findBestMove } from '../src/engines/chessEngine.js';
import { evaluateWithStockfish, parseUciInfoLine } from '../src/engines/stockfishUci.js';
import { detectOpening, queryOpeningExplorer } from '../src/engines/openingBook.js';
import { generateCoachExplanation, validateSuggestedLine } from '../src/services/aiCoachService.js';
import { assessFairPlay } from '../src/services/antiCheatService.js';
import { validateLoginBody, validateMovePayload, validateRegisterBody } from '../src/validation/schemas.js';
import { signRefreshToken, verifyRefreshToken } from '../src/middleware/auth.js';
import { createAnalysisJob, getAnalysisJob, verifyMistakeRetry } from '../src/services/analysisService.js';
import { verifyFirebaseIdToken } from '../src/services/firebaseAuthService.js';
import { db } from '../src/store/db.js';
import { createApp } from '../src/index.js';

function installTestDatabaseTables() {
  const tables = {
    user_sessions: [],
    auth_tokens: [],
    auth_accounts: [],
    subscription_plans: [
      {
        id: 'plan-free',
        name: 'Free',
        billing_interval: 'monthly',
        price_minor: 0,
        currency: 'USD',
        entitlements: {
          unlimitedPuzzles: true,
          dailyReviews: 1,
          puzzleRushLimit: 1,
          aiCoachQueriesPerDay: 2,
          noAds: false,
        },
        is_active: true,
      },
      {
        id: 'plan-gold',
        name: 'Gold',
        billing_interval: 'monthly',
        price_minor: 499,
        currency: 'USD',
        entitlements: {
          unlimitedPuzzles: true,
          dailyReviews: 10,
          puzzleRushLimit: 10,
          aiCoachQueriesPerDay: 20,
          noAds: true,
        },
        is_active: true,
      },
    ],
    subscriptions: [],
    payments: [],
    payment_webhook_events: [],
    saved_analyses: [],
    courses: [
      {
        id: 'course-tactics-101',
        title: 'Mastering Tactical Forks & Pins',
        description: 'Spot double attacks and pins.',
        category: 'tactics',
        difficulty: 'beginner',
        instructor: 'PlayChessOnline Coach',
        estimated_minutes: 25,
        is_published: true,
        lessons: [
          {
            id: 'lesson-fork-1',
            title: 'Royal Knight Fork on f7',
            sequenceNumber: 1,
            lessonType: 'interactive',
            fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
            solutionUci: 'f3g5',
            explanation: 'Ng5 hits f7 twice.',
          },
        ],
        created_at: new Date().toISOString(),
      },
    ],
    lesson_progress: [],
    practice_drills: [
      { id: 'd1', title: 'Lucena', category: 'endgame', difficulty: 'intermediate', fen: '8/8/8/8/8/8/8/8 w - - 0 1', goal: 'Bridge' },
      { id: 'd2', title: 'Philidor', category: 'endgame', difficulty: 'intermediate', fen: '8/8/8/8/8/8/8/8 w - - 0 1', goal: 'Cutoff' },
      { id: 'd3', title: 'KQK Mate', category: 'checkmate', difficulty: 'beginner', fen: '8/8/8/8/8/8/8/8 w - - 0 1', goal: 'Mate' },
      { id: 'd4', title: 'Back Rank', category: 'tactics', difficulty: 'beginner', fen: '8/8/8/8/8/8/8/8 w - - 0 1', goal: 'Back rank' },
    ],
    friendships: [],
    clubs: [],
    club_discussions: [],
    messages: [],
    notifications: [],
    tournaments: [],
    tournament_rounds: [],
    tournament_pairings: [],
    rating_history: [],
    puzzle_attempts: [],
    puzzle_rush_sessions: [],
    analysis_jobs: [],
    game_analyses: [],
    move_analyses: [],
    ai_explanations: [],
    game_moves: [],
    game_events: [],
    platform_config: [],
    audit_logs: [],
  };

  db.setTestQueryHandler(async (sql, params = []) => {
    const q = sql.trim();
    const parseJson = (v) => (typeof v === 'string' ? JSON.parse(v) : v);

    if (q.startsWith('INSERT INTO user_sessions')) {
      tables.user_sessions.push({
        id: params[0],
        user_id: params[1],
        refresh_token_hash: params[2],
        device_info: parseJson(params[3]),
        expires_at: params[4],
        revoked_at: null,
        created_at: new Date().toISOString(),
      });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM user_sessions WHERE id =')) {
      return { rows: tables.user_sessions.filter((s) => s.id === params[0]) };
    }
    if (q.startsWith('UPDATE user_sessions SET revoked_at')) {
      for (const s of tables.user_sessions) {
        if (s.id === params[0] || s.user_id === params[0]) s.revoked_at = new Date().toISOString();
      }
      return { rows: [] };
    }
    if (q.startsWith('INSERT INTO auth_accounts')) {
      if (!tables.auth_accounts.some((a) => a.provider === params[2] && a.provider_user_id === params[3])) {
        tables.auth_accounts.push({ id: params[0], user_id: params[1], provider: params[2], provider_user_id: params[3] });
      }
      return { rows: [] };
    }
    if (q.startsWith('SELECT user_id FROM auth_accounts')) {
      return { rows: tables.auth_accounts.filter((a) => a.provider === params[0] && a.provider_user_id === params[1]) };
    }
    if (q.startsWith('SELECT * FROM subscriptions WHERE user_id =')) {
      return { rows: tables.subscriptions.filter((s) => s.user_id === params[0]) };
    }
    if (q.startsWith('INSERT INTO subscriptions')) {
      const row = {
        user_id: params[0],
        id: params[1],
        plan_id: params[2],
        provider: params[3],
        status: params[4],
        price_minor: params[5],
        currency: params[6],
        entitlements: parseJson(params[7]),
        current_period_start: params[8],
        current_period_end: params[9],
        cancelled_at: null,
      };
      const idx = tables.subscriptions.findIndex((s) => s.user_id === row.user_id);
      if (idx >= 0) tables.subscriptions[idx] = row;
      else tables.subscriptions.push(row);
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM subscription_plans WHERE is_active')) {
      return { rows: tables.subscription_plans.filter((p) => p.is_active) };
    }
    if (q.startsWith('SELECT * FROM subscription_plans WHERE id =')) {
      return { rows: tables.subscription_plans.filter((p) => p.id === params[0]) };
    }
    if (q.startsWith('INSERT INTO payments')) {
      tables.payments.push({ id: params[0], user_id: params[1], subscription_id: params[2], provider: params[3], provider_payment_id: params[4], amount_minor: params[5], currency: params[6], status: params[7], created_at: params[8] });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM saved_analyses WHERE user_id =')) {
      return { rows: tables.saved_analyses.filter((a) => a.user_id === params[0]) };
    }
    if (q.startsWith('INSERT INTO saved_analyses')) {
      tables.saved_analyses.push({ id: params[0], user_id: params[1], title: params[2], fen: params[3], pgn: params[4], notes: params[5], variations: parseJson(params[6]) });
      return { rows: [] };
    }
    if (q.startsWith('SELECT lessons FROM courses')) {
      return { rows: tables.courses.map((c) => ({ lessons: c.lessons })) };
    }
    if (q.startsWith('SELECT * FROM courses')) {
      return { rows: tables.courses };
    }
    if (q.startsWith('INSERT INTO lesson_progress')) {
      tables.lesson_progress.push({ id: params[0], user_id: params[1], lesson_id: params[2], score: params[3], status: params[4], completed_at: params[5] });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM practice_drills')) {
      return { rows: tables.practice_drills };
    }
    if (q.startsWith('INSERT INTO clubs')) {
      tables.clubs.push({ id: params[0], name: params[1], description: params[2], visibility: params[3], owner_id: params[4], members: parseJson(params[5]), created_at: new Date().toISOString() });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM clubs')) {
      return { rows: tables.clubs };
    }
    if (q.startsWith('INSERT INTO notifications')) {
      tables.notifications.push({ id: params[0], user_id: params[1], notification_type: params[2], title: params[3], payload: parseJson(params[4]), read_at: null, created_at: params[5] });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM notifications WHERE user_id =')) {
      return { rows: tables.notifications.filter((n) => n.user_id === params[0]) };
    }
    if (q.startsWith('INSERT INTO tournaments')) {
      tables.tournaments.push({ id: params[0], name: params[1], description: params[2], format: params[3], time_control: params[4], status: params[5], max_players: params[6], total_rounds: params[7], current_round: params[8], participants: parseJson(params[9]), start_at: params[10] });
      return { rows: [] };
    }
    if (q.startsWith('SELECT * FROM tournaments WHERE id =')) {
      return { rows: tables.tournaments.filter((t) => t.id === params[0]) };
    }
    if (q.startsWith('SELECT * FROM tournaments')) {
      return { rows: tables.tournaments };
    }
    if (q.startsWith('UPDATE tournaments SET participants =')) {
      const t = tables.tournaments.find((x) => x.id === params[1]);
      if (t) t.participants = parseJson(params[0]);
      return { rows: [] };
    }
    if (q.startsWith('UPDATE tournaments SET status =')) {
      const t = tables.tournaments.find((x) => x.id === params[params.length - 1]);
      if (t) {
        t.status = 'active';
        t.current_round = params[0];
      }
      return { rows: [] };
    }
    if (q.startsWith('INSERT INTO tournament_pairings')) {
      tables.tournament_pairings.push({ id: params[0], tournament_id: params[1], round_number: params[2], white_user_id: params[3], white_username: params[4], black_user_id: params[5], black_username: params[6], result: params[7] });
      return { rows: [] };
    }
    if (q.startsWith('INSERT INTO platform_config')) {
      const idx = tables.platform_config.findIndex((c) => c.key === params[0]);
      const row = { key: params[0], value: parseJson(params[1]) };
      if (idx >= 0) tables.platform_config[idx] = row;
      else tables.platform_config.push(row);
      return { rows: [] };
    }
    if (q.startsWith('SELECT key, value FROM platform_config')) {
      return { rows: tables.platform_config };
    }
    return { rows: [] };
  });
}

installTestDatabaseTables();

test('calculateElo updates ratings accurately on white win', () => {
  const res = calculateElo(1200, 1200, 1, 20, 20);
  assert.equal(res.whiteRating, 1212);
  assert.equal(res.blackRating, 1188);
  assert.equal(res.whiteDelta, 12);
  assert.equal(res.blackDelta, -12);
});

test('evaluateBoard returns 0 for starting position', () => {
  const chess = new Chess();
  assert.equal(evaluateBoard(chess), 0);
});

test('findBestMove finds mate in 1 on back rank', () => {
  const fen = '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1';
  const result = findBestMove(fen, 2, 0);
  assert.ok(result);
  assert.equal(`${result.move.from}${result.move.to}`, 'd1d8');
});

test('analyzeGame produces per-move evaluation and accuracy', () => {
  const pgn = '1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5';
  const res = analyzeGame({ pgn, depth: 1 });
  assert.equal(res.analysis.length, 6);
  assert.ok(res.summary.whiteAccuracy > 50);
  assert.ok(res.summary.blackAccuracy > 50);
});

test('calculateGlicko2 updates ratings and reduces RD after game', () => {
  const res = calculateGlicko2({ rating: 1200, rd: 350 }, { rating: 1200, rd: 350 }, 1);
  assert.ok(res.white.rating > 1200);
  assert.ok(res.black.rating < 1200);
  assert.ok(res.white.rd < 350);
  assert.ok(res.black.rd < 350);
});

test('validation schemas enforce register, login, and move contracts', () => {
  assert.equal(validateRegisterBody({ username: 'a', email: 'bad', password: '123' }).ok, false);
  assert.equal(
    validateRegisterBody({ username: 'magnus_99', email: 'm@chess.dev', password: 'secret123' }).ok,
    true,
  );
  assert.equal(validateLoginBody({ identifier: 'm@chess.dev', password: 'secret123' }).ok, true);
  assert.equal(validateMovePayload({ gameId: 'g1', from: 'e2', to: 'e4' }).ok, true);
  assert.equal(validateMovePayload({ gameId: 'g1', from: 'z9', to: 'e4' }).ok, false);
});

test('parseUciInfoLine and evaluateWithStockfish produce structured evals', async () => {
  const info = parseUciInfoLine('info depth 14 multipv 1 nodes 45000 score cp 42 pv e2e4 e7e5');
  assert.equal(info.depth, 14);
  assert.equal(info.evalCp, 42);
  assert.deepEqual(info.pv, ['e2e4', 'e7e5']);

  const res = await evaluateWithStockfish('6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1', { depth: 4 });
  assert.equal(res.bestMove, 'd1d8');
});

test('AI Coach validates legal lines and caches explanations', async () => {
  const fen = 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1';
  const valid = validateSuggestedLine(fen, ['e7e5', 'g1f3', 'illegalMove']);
  assert.deepEqual(valid, ['e5', 'Nf3']);

  const first = await generateCoachExplanation({
    fen,
    playedMove: 'e5',
    bestMove: 'e5',
    evalBeforeCp: 25,
    evalAfterCp: 20,
    principalVariation: ['e7e5', 'g1f3'],
  });
  assert.equal(first.cached, false);
  assert.ok(first.explanation.includes('e5'));

  const second = await generateCoachExplanation({
    fen,
    playedMove: 'e5',
    bestMove: 'e5',
    evalBeforeCp: 25,
    evalAfterCp: 20,
    principalVariation: ['e7e5', 'g1f3'],
  });
  assert.equal(second.cached, true);
});

test('assessFairPlay flags suspicious engine-level correlation', () => {
  const cleanMoves = Array.from({ length: 20 }, (_, i) => ({
    playedMove: i % 2 === 0 ? 'e4' : 'd4',
    bestMove: 'e4',
    centipawnLoss: 35,
  }));
  assert.equal(assessFairPlay(cleanMoves).flagged, false);

  const suspiciousMoves = Array.from({ length: 20 }, () => ({
    playedMove: 'Nf3',
    bestMove: 'Nf3',
    centipawnLoss: 3,
  }));
  assert.equal(assessFairPlay(suspiciousMoves).flagged, true);
});

test('refresh token signing/verification and expectedVersion move validation work', () => {
  const token = signRefreshToken({ id: 'u1' }, 'sess-123');
  const decoded = verifyRefreshToken(token);
  assert.equal(decoded.id, 'u1');
  assert.equal(decoded.sessionId, 'sess-123');
  assert.equal(decoded.type, 'refresh');

  assert.equal(validateMovePayload({ gameId: 'g1', from: 'e2', to: 'e4', expectedVersion: 0 }).ok, true);
  assert.equal(validateMovePayload({ gameId: 'g1', from: 'e2', to: 'e4', expectedVersion: -1 }).ok, false);
});

test('createAnalysisJob processes PGN asynchronously and verifyMistakeRetry validates best move', async () => {
  const job = createAnalysisJob({ pgn: '1. e4 e5 2. Nf3 Nc6', depth: 1 });
  assert.ok(job.id.startsWith('job-'));
  await new Promise((r) => setTimeout(r, 150));
  const done = await getAnalysisJob(job.id);
  assert.equal(done.status, 'completed');
  assert.equal(done.result.analysis.length, 4);

  const retryOk = verifyMistakeRetry({
    fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
    playedMove: 'd1d8',
    bestMove: 'd1d8',
  });
  assert.equal(retryOk.correct, true);
});

test('detectOpening and queryOpeningExplorer return ECO and continuations', () => {
  const opening = detectOpening(['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5']);
  assert.equal(opening.eco, 'C53');
  assert.ok(opening.name.includes('Italian'));

  const explorer = queryOpeningExplorer({
    moves: ['e4', 'e5'],
    games: [{ moves: ['e4', 'e5', 'Nf3', 'Nc6'], result: '1-0' }],
  });
  assert.equal(explorer.totalGames, 1);
  assert.equal(explorer.whiteWins, 1);
  assert.ok(explorer.continuations.some((c) => c.san === 'Nf3'));
});

test('Full HTTP API exposes all endpoints and supports optional subscription mode', async () => {
  // Seed minimal in-memory data for API integration check
  db.data.puzzles = [
    {
      id: 'p1',
      title: 'Back Rank Mate',
      theme: 'Mate in 1',
      rating: 700,
      fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
      moves: ['d1d8'],
      description: 'Mate on d8',
      isDaily: true,
    },
  ];
  db.data.users.push({
    id: 'user-admin-test',
    username: 'admin_test',
    email: 'admin_test@playchessonline.com',
    passwordHash: bcrypt.hashSync('admin123', 10),
    role: 'admin',
    country: 'US',
    avatar: '♚',
    bio: '',
    ratings: { bullet: 1800, blitz: 1800, rapid: 1800, classical: 1800, puzzle: 1800 },
    glicko2: {},
    stats: { wins: 0, losses: 0, draws: 0, puzzlesSolved: 0 },
    onboarding: {},
    banned: false,
    createdAt: new Date().toISOString(),
  });

  const { app } = createApp();

  const req = (path, options = {}) =>
    new Promise((resolve, reject) => {
      const socket = new PassThrough();
      socket.remoteAddress = '127.0.0.1';
      const incoming = new http.IncomingMessage(socket);
      incoming.method = options.method || 'GET';
      incoming.url = path;
      const bodyStr = options.body ? String(options.body) : '';
      incoming.headers = {
        'content-type': 'application/json',
        ...(bodyStr ? { 'content-length': String(Buffer.byteLength(bodyStr)) } : {}),
        ...Object.fromEntries(
          Object.entries(options.headers || {}).map(([k, v]) => [k.toLowerCase(), v]),
        ),
      };

      const res = new http.ServerResponse(incoming);
      const chunks = [];
      res.assignSocket(new PassThrough());
      res.write = (chunk) => {
        chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(String(chunk)));
        return true;
      };
      const origEnd = res.end.bind(res);
      res.end = (chunk, ...rest) => {
        if (chunk) chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(String(chunk)));
        const raw = Buffer.concat(chunks).toString('utf8');
        const idx = raw.indexOf('\r\n\r\n');
        const text = idx !== -1 ? raw.slice(idx + 4) : raw;
        let json = null;
        try { json = JSON.parse(text); } catch { json = text; }
        origEnd();
        resolve({ status: res.statusCode, data: json });
      };

      if (bodyStr) incoming.push(bodyStr);
      incoming.push(null);

      try {
        app(incoming, res);
      } catch (err) {
        reject(err);
      }
    });

  try {
    // 1. API discovery & health
    const catalog = await req('/api');
    assert.equal(catalog.status, 200);
    assert.equal(catalog.data.subscriptionModel, 'optional');
    assert.ok(catalog.data.endpoints.tournaments.length > 0);

    // 2. Register, onboarding, profile, insights
    const reg = await req('/api/auth/register', {
      method: 'POST',
      body: JSON.stringify({ username: 'api_tester', email: 'api_tester@chess.dev', password: 'password123' }),
    });
    assert.equal(reg.status, 201);
    const token = reg.data.token;
    const authHeader = { Authorization: `Bearer ${token}` };

    const onb = await req('/api/users/onboarding', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ experienceLevel: 'intermediate', goals: ['Improve rating'], preferredTimeControl: '5+0' }),
    });
    assert.equal(onb.status, 200);
    assert.equal(onb.data.user.experienceLevel, 'intermediate');

    const insights = await req('/api/users/me/insights', { headers: authHeader });
    assert.equal(insights.status, 200);
    assert.ok(insights.data.insights.ratings);

    // 3. Optional subscription status & unlimited access when subscriptionEnabled=false
    const billingStatus = await req('/api/billing/status');
    assert.equal(billingStatus.status, 200);
    assert.equal(billingStatus.data.subscriptionEnabled, false);

    for (let i = 0; i < 3; i += 1) {
      const rush = await req('/api/puzzles/rush/start', { method: 'POST', headers: authHeader, body: JSON.stringify({ mode: '3min' }) });
      assert.equal(rush.status, 200);
      assert.equal(rush.data.entitlement.enforced, false);
    }

    // 4. Save game, opening explorer, validate-fen, saved analysis
    const savedGame = await req('/api/games/save', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ pgn: '1. e4 e5 2. Nf3 Nc6 3. Bc4', result: '1-0' }),
    });
    assert.equal(savedGame.status, 201);
    assert.equal(savedGame.data.game.openingEco, 'C50');

    const pgnRes = await req(`/api/games/${savedGame.data.game.id}/pgn`);
    assert.equal(pgnRes.status, 200);
    assert.ok(pgnRes.data.includes('[ECO "C50"]'));

    const savedAnalysis = await req('/api/analysis/saved', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({
        title: 'Italian study',
        fen: 'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3',
        notes: 'Key bishop diagonal',
      }),
    });
    assert.equal(savedAnalysis.status, 201);

    // 5. Learn verify & practice drills
    const verifyLesson = await req('/api/learn/lessons/lesson-fork-1/verify', {
      method: 'POST',
      body: JSON.stringify({ move: 'f3g5' }),
    });
    assert.equal(verifyLesson.status, 200);
    assert.equal(verifyLesson.data.correct, true);

    const practice = await req('/api/learn/practice');
    assert.equal(practice.status, 200);
    assert.ok(practice.data.drills.length >= 4);

    // 6. Social & Notifications
    const club = await req('/api/social/clubs', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ name: 'Tactics Guild', description: 'Daily study' }),
    });
    assert.equal(club.status, 201);

    const notifs = await req('/api/notifications', { headers: authHeader });
    assert.equal(notifs.status, 200);

    // 7. Admin login, tournament creation + pairings, and optional subscription toggle
    const adminLogin = await req('/api/auth/login', {
      method: 'POST',
      body: JSON.stringify({ identifier: 'admin_test', password: 'admin123' }),
    });
    assert.equal(adminLogin.status, 200);
    const adminHeader = { Authorization: `Bearer ${adminLogin.data.token}` };

    const tour = await req('/api/tournaments', {
      method: 'POST',
      headers: adminHeader,
      body: JSON.stringify({ name: 'Friday Arena', format: 'swiss', timeControl: '3+2' }),
    });
    assert.equal(tour.status, 201);
    const tourId = tour.data.tournament.id;

    await req(`/api/tournaments/${tourId}/register`, { method: 'POST', headers: authHeader });
    await req(`/api/tournaments/${tourId}/register`, { method: 'POST', headers: adminHeader });

    const round1 = await req(`/api/tournaments/${tourId}/start`, { method: 'POST', headers: adminHeader });
    assert.equal(round1.status, 200);
    assert.equal(round1.data.pairings.length, 1);

    // Enable optional subscription enforcement via Admin Config and verify quota check triggers (402)
    const cfgPatch = await req('/api/admin/config', {
      method: 'PATCH',
      headers: adminHeader,
      body: JSON.stringify({ subscriptionEnabled: true }),
    });
    assert.equal(cfgPatch.status, 200);
    assert.equal(cfgPatch.data.config.subscriptionEnabled, true);

    const firstReview = await req('/api/analysis/jobs', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1' }),
    });
    assert.equal(firstReview.status, 202);

    const secondReview = await req('/api/analysis/jobs', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1' }),
    });
    assert.equal(secondReview.status, 402);

    // Checkout Gold plan and verify quota unlocks
    const checkout = await req('/api/billing/checkout', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ planId: 'plan-gold' }),
    });
    assert.equal(checkout.status, 201);

    const thirdReview = await req('/api/analysis/jobs', {
      method: 'POST',
      headers: authHeader,
      body: JSON.stringify({ fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1' }),
    });
    assert.equal(thirdReview.status, 202);

    // Reset subscriptionEnabled back to false
    await req('/api/admin/config', {
      method: 'PATCH',
      headers: adminHeader,
      body: JSON.stringify({ subscriptionEnabled: false }),
    });
  } finally {
    // in-process dispatch, no TCP server to close
  }
});

test('Firebase Auth RS256 verification and /api/auth/google login flow', async () => {
  const { publicKey, privateKey } = crypto.generateKeyPairSync('rsa', {
    modulusLength: 2048,
    publicKeyEncoding: { type: 'spki', format: 'pem' },
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  });
  const projectId = 'playchessonline-test-proj';
  const kid = 'firebase-test-kid-1';

  const signedGoogleJwt = jwt.sign(
    {
      sub: 'firebase-uid-google-123',
      email: 'gplayer@gmail.com',
      email_verified: true,
      name: 'GM Google',
      firebase: { sign_in_provider: 'google.com' },
      auth_time: Math.floor(Date.now() / 1000) - 5,
    },
    privateKey,
    {
      algorithm: 'RS256',
      keyid: kid,
      audience: projectId,
      issuer: `https://securetoken.google.com/${projectId}`,
      expiresIn: '1h',
    },
  );

  // 1. Direct RS256 verification against Google-format cert map
  const claims = await verifyFirebaseIdToken(signedGoogleJwt, {
    projectId,
    fetchCerts: async () => ({ [kid]: publicKey }),
  });
  assert.equal(claims.uid, 'firebase-uid-google-123');
  assert.equal(claims.email, 'gplayer@gmail.com');
  assert.equal(claims.signInProvider, 'google.com');

  // 2. Reject invalid audience / forged tokens
  await assert.rejects(() =>
    verifyFirebaseIdToken(signedGoogleJwt, {
      projectId: 'wrong-project',
      fetchCerts: async () => ({ [kid]: publicKey }),
    }),
  );

  // 3. Full HTTP POST /api/auth/google route using the verified Firebase ID token
  const { app } = createApp();
  app.locals.verifyFirebaseIdToken = (token) =>
    verifyFirebaseIdToken(token, {
      projectId,
      fetchCerts: async () => ({ [kid]: publicKey }),
    });

  const dispatch = (path, body) =>
    new Promise((resolve) => {
      const socket = new PassThrough();
      const incoming = new http.IncomingMessage(socket);
      incoming.method = 'POST';
      incoming.url = path;
      const bodyStr = JSON.stringify(body);
      incoming.headers = {
        'content-type': 'application/json',
        'content-length': String(Buffer.byteLength(bodyStr)),
      };
      const res = new http.ServerResponse(incoming);
      const chunks = [];
      res.assignSocket(new PassThrough());
      res.write = (chunk) => {
        chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(String(chunk)));
        return true;
      };
      const origEnd = res.end.bind(res);
      res.end = (chunk) => {
        if (chunk) chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(String(chunk)));
        const raw = Buffer.concat(chunks).toString('utf8');
        const idx = raw.indexOf('\r\n\r\n');
        origEnd();
        resolve({ status: res.statusCode, data: JSON.parse(idx !== -1 ? raw.slice(idx + 4) : raw) });
      };
      incoming.push(bodyStr);
      incoming.push(null);
      app(incoming, res);
    });

  const googleRes = await dispatch('/api/auth/google', { idToken: signedGoogleJwt });
  assert.equal(googleRes.status, 200);
  assert.ok(googleRes.data.token);
  assert.ok(googleRes.data.refreshToken);
  assert.equal(googleRes.data.user.email, 'gplayer@gmail.com');
  assert.equal(googleRes.data.user.emailVerified, true);
  assert.equal(googleRes.data.firebase.provider, 'google.com');

  // Unverified raw Google oauth without idToken is rejected
  const rawOauthRes = await dispatch('/api/auth/oauth', {
    provider: 'google',
    providerUserId: 'fake',
    email: 'fake@gmail.com',
  });
  assert.equal(rawOauthRes.status, 400);
});
