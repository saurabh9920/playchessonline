import { Router } from 'express';
import { Chess } from 'chess.js';
import { v4 as uuidv4 } from 'uuid';
import { optionalAuth, requireAuth } from '../middleware/auth.js';
import { optionalEntitlement } from '../middleware/entitlements.js';
import { db } from '../store/db.js';
import {
  cancelAnalysisJob,
  createAnalysisJob,
  getAnalysisJob,
  getGameReview,
  verifyMistakeRetry,
} from '../services/analysisService.js';
import { generateCoachExplanation } from '../services/aiCoachService.js';
import { queryOpeningExplorer } from '../engines/openingBook.js';
import { validateBody, validateSavedAnalysisBody } from '../validation/schemas.js';

const router = Router();

router.post('/jobs', optionalAuth, optionalEntitlement('dailyReviews'), (req, res) => {
  const { gameId = null, pgn = '', fen = '', depth = 8 } = req.body || {};
  if (!pgn && !fen) {
    return res.status(400).json({ error: 'Provide either pgn or fen' });
  }
  const job = createAnalysisJob({
    gameId,
    pgn,
    fen,
    depth,
    requestedBy: req.user?.id || null,
  });
  res.status(202).json({ job, entitlement: req.entitlement });
});

router.get('/jobs/:jobId', async (req, res) => {
  const job = await getAnalysisJob(req.params.jobId);
  if (!job) return res.status(404).json({ error: 'Analysis job not found' });
  res.json({ job });
});

router.post('/jobs/:jobId/cancel', (req, res) => {
  const job = cancelAnalysisJob(req.params.jobId);
  if (!job) return res.status(404).json({ error: 'Analysis job not found' });
  res.json({ job });
});

router.post('/games/:gameId/review', optionalAuth, optionalEntitlement('dailyReviews'), (req, res) => {
  const game = db.data.games.find((g) => g.id === req.params.gameId);
  if (!game) return res.status(404).json({ error: 'Game not found' });

  const pgn = game.pgn || (Array.isArray(game.moves) ? game.moves.join(' ') : '');
  const job = createAnalysisJob({
    gameId: game.id,
    pgn,
    fen: pgn ? '' : game.fen,
    depth: Number(req.body?.depth || db.data.platformConfig?.stockfishDepth || 8),
    requestedBy: req.user?.id || null,
  });
  res.status(202).json({ job, entitlement: req.entitlement });
});

router.get('/games/:gameId', async (req, res) => {
  const review = await getGameReview(req.params.gameId);
  if (!review) return res.status(404).json({ error: 'No analysis found for this game' });
  res.json({ review });
});

router.post('/mistake-retry', (req, res) => {
  const { fen, playedMove, bestMove } = req.body || {};
  if (!fen || !playedMove || !bestMove) {
    return res.status(400).json({ error: 'fen, playedMove, and bestMove are required' });
  }
  try {
    const result = verifyMistakeRetry({ fen, playedMove, bestMove });
    if (!result.validMove) return res.status(400).json(result);
    return res.json(result);
  } catch (err) {
    return res.status(400).json({ error: `Invalid FEN: ${err.message}` });
  }
});

router.post('/validate-fen', (req, res) => {
  const { fen } = req.body || {};
  if (!fen) return res.status(400).json({ valid: false, error: 'fen is required' });
  try {
    const chess = new Chess(String(fen).trim());
    res.json({
      valid: true,
      fen: chess.fen(),
      turn: chess.turn() === 'w' ? 'white' : 'black',
      inCheck: chess.inCheck(),
      isGameOver: chess.isGameOver(),
      legalMovesCount: chess.moves().length,
    });
  } catch (err) {
    res.status(400).json({ valid: false, error: err.message });
  }
});

router.get('/opening-explorer', (req, res) => {
  const movesParam = typeof req.query.moves === 'string' ? req.query.moves.trim() : '';
  const moves = movesParam ? movesParam.split(',').map((s) => s.trim()).filter(Boolean) : [];
  const fen = typeof req.query.fen === 'string' && req.query.fen.trim() ? req.query.fen.trim() : null;
  try {
    res.json(queryOpeningExplorer({ moves, fen, games: db.data.games }));
  } catch (err) {
    res.status(400).json({ error: `Invalid opening query: ${err.message}` });
  }
});

router.get('/saved', requireAuth, async (req, res) => {
  const r = await db.query(
    'SELECT * FROM saved_analyses WHERE user_id = $1 ORDER BY updated_at DESC LIMIT 50',
    [req.user.id],
  );
  res.json({ saved: r.rows });
});

router.post('/saved', requireAuth, validateBody(validateSavedAnalysisBody), async (req, res) => {
  const { title, fen, pgn, notes, variations } = req.validatedBody;
  try {
    new Chess(fen);
  } catch (err) {
    return res.status(400).json({ error: `Invalid FEN: ${err.message}` });
  }

  const item = {
    id: `sa-${uuidv4().slice(0, 8)}`,
    userId: req.user.id,
    title,
    fen,
    pgn,
    notes,
    variations,
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  };

  await db.query(
    `INSERT INTO saved_analyses (id, user_id, title, fen, pgn, notes, variations)
     VALUES ($1,$2,$3,$4,$5,$6,$7::jsonb)`,
    [item.id, item.userId, item.title, item.fen, item.pgn, item.notes, JSON.stringify(item.variations)],
  );

  res.status(201).json({ saved: item });
});

router.delete('/saved/:id', requireAuth, async (req, res) => {
  await db.query('DELETE FROM saved_analyses WHERE id = $1 AND user_id = $2', [req.params.id, req.user.id]);
  res.json({ ok: true });
});

router.post('/coach', optionalAuth, optionalEntitlement('aiCoachQueriesPerDay'), async (req, res) => {
  if (db.data.platformConfig?.aiCoachEnabled === false) {
    return res.status(503).json({ error: 'AI Coach is currently disabled by administrator' });
  }

  const {
    fen,
    playedMove,
    bestMove,
    evalBeforeCp = 0,
    evalAfterCp = 0,
    principalVariation = [],
    question = null,
  } = req.body || {};

  if (!fen) {
    return res.status(400).json({ error: 'fen is required' });
  }

  try {
    new Chess(fen);
  } catch (err) {
    return res.status(400).json({ error: `Invalid FEN: ${err.message}` });
  }

  const coaching = await generateCoachExplanation({
    fen,
    playedMove,
    bestMove,
    evalBeforeCp: Number(evalBeforeCp) || 0,
    evalAfterCp: Number(evalAfterCp) || 0,
    principalVariation: Array.isArray(principalVariation) ? principalVariation : [],
    question: question ? String(question).slice(0, 400) : null,
  });

  res.json({ coaching, entitlement: req.entitlement });
});

export default router;
