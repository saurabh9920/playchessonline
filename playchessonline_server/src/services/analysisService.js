import { v4 as uuidv4 } from 'uuid';
import { Chess } from 'chess.js';
import { evaluateWithStockfish } from '../engines/stockfishUci.js';
import { detectOpening } from '../engines/openingBook.js';
import { db } from '../store/db.js';

const jobs = new Map();
const reviewsByGameId = new Map();

export const ANALYSIS_STATUS = Object.freeze({
  PENDING: 'pending',
  QUEUED: 'queued',
  RUNNING: 'running',
  COMPLETED: 'completed',
  FAILED: 'failed',
  CANCELLED: 'cancelled',
});

function classifyMove(evalBeforeCp, evalAfterCp, color, playedUci, bestUci, moveObj) {
  const sign = color === 'w' ? 1 : -1;
  const beforeForSide = evalBeforeCp * sign;
  const afterForSide = evalAfterCp * sign;
  const loss = Math.max(0, beforeForSide - afterForSide);

  if (beforeForSide >= 300 && afterForSide < 120 && loss >= 180) {
    return 'Missed Win';
  }
  if (playedUci === bestUci || loss <= 5) {
    // Check if sacrifice / forcing tactical strike
    if (moveObj && !moveObj.captured && moveObj.san.includes('+')) return 'Great';
    return 'Best';
  }
  if (loss <= 15) return 'Excellent';
  if (loss <= 45) return 'Good';
  if (loss <= 100) return 'Inaccuracy';
  if (loss <= 250) return 'Mistake';
  return 'Blunder';
}

async function analyzePgnWithStockfish(pgn, depth) {
  const loader = new Chess();
  loader.loadPgn(pgn);
  const history = loader.history({ verbose: true });

  const replay = new Chess();
  const analysis = [];
  let prevEval = await evaluateWithStockfish(replay.fen(), { depth, multiPv: 1, timeoutMs: 2500 });

  for (let i = 0; i < history.length; i += 1) {
    const move = history[i];
    const fenBefore = replay.fen();
    replay.move(move);
    const fenAfter = replay.fen();
    const afterEval = await evaluateWithStockfish(fenAfter, { depth, multiPv: 1, timeoutMs: 2500 });
    const uci = `${move.from}${move.to}${move.promotion || ''}`;

    const classification = classifyMove(
      prevEval.evalCp,
      afterEval.evalCp,
      move.color,
      uci,
      prevEval.bestMove,
      move,
    );

    const bestMoveSan = (() => {
      if (!prevEval.bestMove) return move.san;
      try {
        const tmp = new Chess(fenBefore);
        const bm = tmp.move({
          from: prevEval.bestMove.slice(0, 2),
          to: prevEval.bestMove.slice(2, 4),
          promotion: prevEval.bestMove[4],
        });
        return bm?.san || prevEval.bestMove;
      } catch {
        return prevEval.bestMove;
      }
    })();

    analysis.push({
      ply: i + 1,
      moveNumber: Math.floor(i / 2) + 1,
      color: move.color === 'w' ? 'white' : 'black',
      san: move.san,
      uci,
      fen: fenAfter,
      fenBefore,
      fenAfter,
      evalCp: afterEval.evalCp,
      evalBeforeCp: prevEval.evalCp,
      evalAfterCp: afterEval.evalCp,
      bestMove: prevEval.bestMove,
      bestMoveSan,
      cpLoss: Math.max(0, (prevEval.evalCp - afterEval.evalCp) * (move.color === 'w' ? 1 : -1)),
      depth: afterEval.depth || depth,
      nodes: afterEval.nodes || 0,
      principalVariation: prevEval.lines?.[0]?.pv || [],
      classification,
      engine: afterEval.engine,
    });

    prevEval = afterEval;
  }

  const calcAccuracy = (color) => {
    const sideMoves = analysis.filter((m) => m.color === color);
    if (!sideMoves.length) return 100;
    const weights = {
      Brilliant: 100,
      Great: 98,
      Best: 100,
      Excellent: 94,
      Good: 86,
      Inaccuracy: 68,
      Mistake: 42,
      'Missed Win': 35,
      Blunder: 12,
    };
    const total = sideMoves.reduce((sum, m) => sum + (weights[m.classification] ?? 75), 0);
    return Number((total / sideMoves.length).toFixed(1));
  };

  const criticalMoments = analysis
    .filter((m) => ['Blunder', 'Mistake', 'Missed Win', 'Great', 'Brilliant'].includes(m.classification))
    .map((m) => ({
      ply: m.ply,
      moveNumber: m.moveNumber,
      color: m.color,
      san: m.san,
      bestMoveSan: m.bestMoveSan,
      classification: m.classification,
      fenBefore: m.fenBefore,
      evalBeforeCp: m.evalBeforeCp,
      evalAfterCp: m.evalAfterCp,
    }));

  const opening = detectOpening(history.map((m) => m.san));

  return {
    analysis,
    criticalMoments,
    opening,
    summary: {
      totalPlies: analysis.length,
      whiteAccuracy: calcAccuracy('white'),
      blackAccuracy: calcAccuracy('black'),
      blunders: analysis.filter((m) => m.classification === 'Blunder').length,
      mistakes: analysis.filter((m) => m.classification === 'Mistake').length,
      inaccuracies: analysis.filter((m) => m.classification === 'Inaccuracy').length,
      missedWins: analysis.filter((m) => m.classification === 'Missed Win').length,
    },
  };
}

function persistJob(job) {
  db.query(
    `INSERT INTO analysis_jobs (id, game_id, requested_by, engine_version, configuration, status, progress, result, error_message, created_at, completed_at)
     VALUES ($1,$2,$3,$4,$5::jsonb,$6,$7,$8::jsonb,$9,$10,$11)
     ON CONFLICT (id) DO UPDATE SET
       status = EXCLUDED.status,
       progress = EXCLUDED.progress,
       result = EXCLUDED.result,
       error_message = EXCLUDED.error_message,
       completed_at = EXCLUDED.completed_at`,
    [
      job.id,
      job.gameId,
      job.requestedBy,
      job.engineVersion,
      JSON.stringify(job.configuration || {}),
      job.status,
      job.progress,
      job.result ? JSON.stringify(job.result) : null,
      job.errorMessage,
      job.createdAt,
      job.completedAt,
    ],
  ).catch((err) => console.error('analysis_jobs persist error:', err.message));
}

async function persistGameReview(job, analyzed) {
  if (!job.gameId) return;
  const review = {
    gameId: job.gameId,
    analysisJobId: job.id,
    ...analyzed,
    createdAt: new Date().toISOString(),
  };
  reviewsByGameId.set(job.gameId, review);

  await db.query(
    `INSERT INTO game_analyses (id, game_id, analysis_job_id, white_accuracy, black_accuracy, summary)
     VALUES ($1,$2,$3,$4,$5,$6::jsonb)
     ON CONFLICT (game_id, analysis_job_id) DO NOTHING`,
    [
      `ga-${uuidv4().slice(0, 8)}`,
      job.gameId,
      job.id,
      analyzed.summary.whiteAccuracy,
      analyzed.summary.blackAccuracy,
      JSON.stringify({ ...analyzed.summary, opening: analyzed.opening, criticalMoments: analyzed.criticalMoments }),
    ],
  ).catch(() => {});

  for (const m of analyzed.analysis) {
    await db.query(
      `INSERT INTO move_analyses (id, game_id, analysis_job_id, ply, evaluation_before, evaluation_after, best_move, played_move, classification, depth, nodes, principal_variation)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12::jsonb)
       ON CONFLICT (game_id, ply, analysis_job_id) DO NOTHING`,
      [
        `ma-${uuidv4().slice(0, 8)}`,
        job.gameId,
        job.id,
        m.ply,
        m.evalBeforeCp,
        m.evalAfterCp,
        m.bestMove || m.bestMoveSan,
        m.san,
        m.classification,
        m.depth || 8,
        m.nodes || 0,
        JSON.stringify(m.principalVariation || []),
      ],
    ).catch(() => {});
  }
}

/**
 * Enqueues and processes a game/position analysis job using Stockfish UCI (with JS fallback).
 */
export function createAnalysisJob({ gameId = null, pgn = '', fen = '', depth = 8, requestedBy = null }) {
  const id = `job-${uuidv4().slice(0, 8)}`;
  const targetDepth = Math.min(18, Math.max(1, Number(depth) || 8));
  const job = {
    id,
    gameId,
    requestedBy,
    status: ANALYSIS_STATUS.QUEUED,
    progress: 0,
    engineVersion: 'stockfish-uci/js-fallback',
    configuration: { depth: targetDepth },
    result: null,
    errorMessage: null,
    createdAt: new Date().toISOString(),
    completedAt: null,
  };
  jobs.set(id, job);
  persistJob(job);

  queueMicrotask(async () => {
    if (job.status === ANALYSIS_STATUS.CANCELLED) return;
    job.status = ANALYSIS_STATUS.RUNNING;
    job.progress = 15;
    persistJob(job);
    try {
      if (pgn) {
        const analyzed = await analyzePgnWithStockfish(pgn, targetDepth);
        job.progress = 90;
        if (job.status === ANALYSIS_STATUS.CANCELLED) return;
        job.result = analyzed;
        await persistGameReview(job, analyzed);
      } else if (fen) {
        const evalResult = await evaluateWithStockfish(fen, { depth: targetDepth, multiPv: 3 });
        job.result = evalResult;
      } else {
        throw new Error('Either pgn or fen is required');
      }
      job.progress = 100;
      job.status = ANALYSIS_STATUS.COMPLETED;
      job.completedAt = new Date().toISOString();
      persistJob(job);
    } catch (err) {
      job.status = ANALYSIS_STATUS.FAILED;
      job.errorMessage = err.message;
      job.completedAt = new Date().toISOString();
      persistJob(job);
    }
  });

  return job;
}

export async function getAnalysisJob(jobId) {
  const cached = jobs.get(jobId);
  if (cached) return cached;
  const res = await db.query('SELECT * FROM analysis_jobs WHERE id = $1', [jobId]).catch(() => ({ rows: [] }));
  if (res.rows[0]) {
    const r = res.rows[0];
    return {
      id: r.id,
      gameId: r.game_id,
      requestedBy: r.requested_by,
      engineVersion: r.engine_version,
      configuration: r.configuration,
      status: r.status,
      progress: r.progress,
      result: r.result,
      errorMessage: r.error_message,
      createdAt: r.created_at,
      completedAt: r.completed_at,
    };
  }
  return null;
}

export async function getGameReview(gameId) {
  if (reviewsByGameId.has(gameId)) return reviewsByGameId.get(gameId);
  const gaRes = await db.query(
    'SELECT * FROM game_analyses WHERE game_id = $1 ORDER BY created_at DESC LIMIT 1',
    [gameId],
  ).catch(() => ({ rows: [] }));
  if (gaRes.rows[0]) {
    const ga = gaRes.rows[0];
    const maRes = await db.query(
      'SELECT * FROM move_analyses WHERE game_id = $1 AND analysis_job_id = $2 ORDER BY ply ASC',
      [gameId, ga.analysis_job_id],
    ).catch(() => ({ rows: [] }));
    return {
      gameId,
      analysisJobId: ga.analysis_job_id,
      summary: ga.summary,
      whiteAccuracy: Number(ga.white_accuracy),
      blackAccuracy: Number(ga.black_accuracy),
      analysis: maRes.rows,
      createdAt: ga.created_at,
    };
  }
  return null;
}

export function cancelAnalysisJob(jobId) {
  const job = jobs.get(jobId);
  if (!job) return null;
  if (
    job.status === ANALYSIS_STATUS.PENDING ||
    job.status === ANALYSIS_STATUS.QUEUED ||
    job.status === ANALYSIS_STATUS.RUNNING
  ) {
    job.status = ANALYSIS_STATUS.CANCELLED;
    job.completedAt = new Date().toISOString();
    persistJob(job);
  }
  return job;
}

/**
 * Validates a user's mistake retry attempt (REVIEW-03).
 */
export function verifyMistakeRetry({ fen, playedMove, bestMove }) {
  const chess = new Chess(fen);
  let moveObj = null;
  const token = String(playedMove || '').trim();
  if (/^[a-h][1-8][a-h][1-8][qrbn]?$/i.test(token)) {
    moveObj = chess.move({
      from: token.slice(0, 2).toLowerCase(),
      to: token.slice(2, 4).toLowerCase(),
      promotion: token[4]?.toLowerCase(),
    });
  } else {
    try {
      moveObj = chess.move(token);
    } catch {
      moveObj = null;
    }
  }
  if (!moveObj) {
    return { validMove: false, correct: false, error: 'Illegal chess move' };
  }

  const playedUci = `${moveObj.from}${moveObj.to}${moveObj.promotion || ''}`;
  const normalizedBest = String(bestMove || '').trim();
  const correct = playedUci === normalizedBest || moveObj.san === normalizedBest;
  return {
    validMove: true,
    correct,
    playedSan: moveObj.san,
    playedUci,
    fenAfter: chess.fen(),
    bestMove: normalizedBest,
  };
}
