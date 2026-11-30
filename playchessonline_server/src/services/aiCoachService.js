import crypto from 'node:crypto';
import { Chess } from 'chess.js';
import { CONFIG } from '../config.js';
import { db } from '../store/db.js';

const PROMPT_VERSION = 'v2.2-grounded';
const explanationCache = new Map();

/**
 * Validates a sequence of UCI or SAN moves against a starting FEN using chess.js.
 * Ensures AI explanations never reference illegal moves.
 * @param {string} fen
 * @param {string[]} moves
 * @returns {string[]} Validated SAN moves
 */
export function validateSuggestedLine(fen, moves = []) {
  const chess = new Chess(fen);
  const validSan = [];

  for (const raw of moves) {
    if (typeof raw !== 'string' || !raw.trim()) break;
    const token = raw.trim();
    let moveObj = null;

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

    if (!moveObj) break;
    validSan.push(moveObj.san);
  }

  return validSan;
}

function buildInputHash(input) {
  return crypto
    .createHash('sha256')
    .update(JSON.stringify({ ...input, promptVersion: PROMPT_VERSION }))
    .digest('hex');
}

function classifyDelta(evalBeforeCp, evalAfterCp, sideToMove) {
  const sign = sideToMove === 'w' ? 1 : -1;
  const lossCp = (evalBeforeCp - evalAfterCp) * sign;
  if (lossCp >= 250) return { label: 'Blunder', concept: 'Tactical oversight or hanging material' };
  if (lossCp >= 100) return { label: 'Mistake', concept: 'Significant positional or tactical concession' };
  if (lossCp >= 45) return { label: 'Inaccuracy', concept: 'Suboptimal piece activity or tempo loss' };
  return { label: 'Solid / Best', concept: 'Maintains balance and piece coordination' };
}

async function callConfiguredLlm({ fen, sideName, playedLabel, bestLabel, evalBeforeStr, evalAfterStr, pvText, question }) {
  if (!CONFIG.LLM_API_KEY || CONFIG.LLM_PROVIDER === 'none') return null;

  const prompt = [
    'You are a grounded chess coach. Never invent chess moves outside the provided engine PV.',
    `FEN: ${fen}`,
    `Side to move: ${sideName}`,
    `Played move: ${playedLabel}, Engine best move: ${bestLabel}`,
    `Eval before: ${evalBeforeStr}, Eval after: ${evalAfterStr}`,
    `Engine PV: ${pvText}`,
    question ? `User question: ${question}` : 'Explain the position and key tactical/positional idea.',
    'Respond in strict JSON with keys: explanation, concept, bestMoveRationale, playedMoveConsequences, suggestedPracticeTopic.',
  ].join('\n');

  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);

  try {
    if (CONFIG.LLM_PROVIDER === 'gemini') {
      const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(CONFIG.LLM_MODEL)}:generateContent?key=${encodeURIComponent(CONFIG.LLM_API_KEY)}`;
      const res = await fetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        signal: controller.signal,
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt }] }],
          generationConfig: { responseMimeType: 'application/json' },
        }),
      });
      if (!res.ok) return null;
      const data = await res.json();
      const rawText = data?.candidates?.[0]?.content?.parts?.[0]?.text;
      return rawText ? JSON.parse(rawText) : null;
    }

    if (CONFIG.LLM_PROVIDER === 'openai') {
      const res = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${CONFIG.LLM_API_KEY}`,
        },
        signal: controller.signal,
        body: JSON.stringify({
          model: CONFIG.LLM_MODEL || 'gpt-4o-mini',
          response_format: { type: 'json_object' },
          messages: [{ role: 'user', content: prompt }],
        }),
      });
      if (!res.ok) return null;
      const data = await res.json();
      const rawText = data?.choices?.[0]?.message?.content;
      return rawText ? JSON.parse(rawText) : null;
    }
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
  }
  return null;
}

/**
 * Generates a position-grounded AI Coach explanation.
 * Uses configured LLM (Gemini/OpenAI) if available, with deterministic engine-grounded fallback.
 */
export async function generateCoachExplanation({
  fen,
  playedMove,
  bestMove,
  evalBeforeCp = 0,
  evalAfterCp = 0,
  principalVariation = [],
  question = null,
}) {
  const chess = new Chess(fen);
  const sideToMove = chess.turn();
  const sideName = sideToMove === 'w' ? 'White' : 'Black';

  const validatedPlayed = playedMove ? validateSuggestedLine(fen, [playedMove]) : [];
  const validatedBest = bestMove ? validateSuggestedLine(fen, [bestMove]) : [];
  const validatedPv = validateSuggestedLine(fen, principalVariation);

  const inputHash = buildInputHash({
    fen,
    playedMove: validatedPlayed[0] || playedMove,
    bestMove: validatedBest[0] || bestMove,
    evalBeforeCp,
    evalAfterCp,
    question,
  });

  if (explanationCache.has(inputHash)) {
    return { ...explanationCache.get(inputHash), cached: true };
  }

  const dbRes = await db.query('SELECT explanation FROM ai_explanations WHERE input_hash = $1', [inputHash]).catch(() => ({ rows: [] }));
  if (dbRes.rows[0]?.explanation) {
    explanationCache.set(inputHash, dbRes.rows[0].explanation);
    return { ...dbRes.rows[0].explanation, cached: true };
  }

  const assessment = classifyDelta(evalBeforeCp, evalAfterCp, sideToMove);
  const bestLabel = validatedBest[0] || bestMove || 'the engine top choice';
  const playedLabel = validatedPlayed[0] || playedMove || 'the played move';
  const pvText = validatedPv.length ? validatedPv.join(' ') : bestLabel;

  const evalBeforeStr = (evalBeforeCp / 100).toFixed(2);
  const evalAfterStr = (evalAfterCp / 100).toFixed(2);

  const llmJson = await callConfiguredLlm({
    fen,
    sideName,
    playedLabel,
    bestLabel,
    evalBeforeStr,
    evalAfterStr,
    pvText,
    question,
  });

  const explanation =
    llmJson?.explanation ||
    (question
      ? `Regarding "${question}": From this position (${sideName} to move), ${bestLabel} is preferred by the engine (continuation: ${pvText}). Evaluation shifts from ${evalBeforeStr} to ${evalAfterStr} after ${playedLabel}.`
      : `${sideName} played ${playedLabel} (${assessment.label}). The engine prefers ${bestLabel}, keeping the evaluation around ${evalBeforeStr} instead of ${evalAfterStr}. Recommended line: ${pvText}.`);

  const result = {
    promptVersion: PROMPT_VERSION,
    inputHash,
    source: llmJson ? `llm-${CONFIG.LLM_PROVIDER}` : 'engine-grounded-coach',
    concept: llmJson?.concept || assessment.concept,
    classification: assessment.label,
    explanation,
    bestMoveRationale:
      llmJson?.bestMoveRationale ||
      `${bestLabel} maximizes piece activity and preserves tactical soundness along ${pvText}.`,
    playedMoveConsequences:
      llmJson?.playedMoveConsequences ||
      (playedLabel === bestLabel
        ? `${playedLabel} matches the engine's top recommendation.`
        : `${playedLabel} allows the opponent counterplay and shifts the evaluation to ${evalAfterStr}.`),
    suggestedPracticeTopic:
      llmJson?.suggestedPracticeTopic ||
      (assessment.label === 'Blunder' || assessment.label === 'Mistake'
        ? 'Tactical Pattern Recognition & Checks/Captures/Threats'
        : 'Positional Improvement & Endgame Technique'),
    validatedPv,
    cached: false,
  };

  explanationCache.set(inputHash, result);
  db.query(
    `INSERT INTO ai_explanations (input_hash, prompt_version, model_provider, explanation)
     VALUES ($1,$2,$3,$4::jsonb)
     ON CONFLICT (input_hash) DO NOTHING`,
    [inputHash, PROMPT_VERSION, result.source, JSON.stringify(result)],
  ).catch((err) => console.error('ai_explanations insert error:', err.message));
  return result;
}
