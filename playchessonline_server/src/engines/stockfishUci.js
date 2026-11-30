import { spawn } from 'node:child_process';
import { Chess } from 'chess.js';
import { findBestMove } from './chessEngine.js';

const STOCKFISH_BIN = process.env.STOCKFISH_PATH || 'stockfish';

/**
 * Parses a Stockfish `info` line into structured evaluation data.
 * @param {string} line
 */
export function parseUciInfoLine(line) {
  if (!line.startsWith('info ') || !line.includes(' pv ')) return null;

  const depthMatch = line.match(/\bdepth (\d+)/);
  const multipvMatch = line.match(/\bmultipv (\d+)/);
  const nodesMatch = line.match(/\bnodes (\d+)/);
  const cpMatch = line.match(/\bscore cp (-?\d+)/);
  const mateMatch = line.match(/\bscore mate (-?\d+)/);
  const pvMatch = line.match(/\bpv (.+)$/);

  if (!pvMatch) return null;

  const evalCp = cpMatch
    ? Number(cpMatch[1])
    : mateMatch
      ? Number(mateMatch[1]) > 0
        ? 10000 - Number(mateMatch[1]) * 10
        : -10000 - Number(mateMatch[1]) * 10
      : 0;

  return {
    depth: depthMatch ? Number(depthMatch[1]) : 1,
    multipv: multipvMatch ? Number(multipvMatch[1]) : 1,
    nodes: nodesMatch ? Number(nodesMatch[1]) : 0,
    evalCp,
    mateIn: mateMatch ? Number(mateMatch[1]) : null,
    pv: pvMatch[1].trim().split(/\s+/),
  };
}

/**
 * Evaluates a FEN using native Stockfish UCI if available, falling back to
 * the built-in JS minimax engine when Stockfish is not installed on the host.
 */
export async function evaluateWithStockfish(fen, { depth = 12, multiPv = 1, timeoutMs = 4000 } = {}) {
  try {
    return await runUciEvaluation(fen, { depth, multiPv, timeoutMs });
  } catch {
    const chess = new Chess(fen);
    const turnSign = chess.turn() === 'w' ? 1 : -1;
    const fallback = findBestMove(fen, Math.min(3, Math.max(1, Math.floor(depth / 4))), 0);
    if (!fallback) {
      return {
        engine: 'js-fallback',
        bestMove: null,
        evalCp: 0,
        depth: 1,
        nodes: 0,
        lines: [],
      };
    }
    const uci = `${fallback.move.from}${fallback.move.to}${fallback.move.promotion || ''}`;
    return {
      engine: 'js-fallback',
      bestMove: uci,
      evalCp: fallback.evalCp * turnSign,
      depth: Math.min(3, depth),
      nodes: 0,
      lines: [
        {
          depth: Math.min(3, depth),
          multipv: 1,
          nodes: 0,
          evalCp: fallback.evalCp * turnSign,
          mateIn: null,
          pv: [uci],
        },
      ],
    };
  }
}

function runUciEvaluation(fen, { depth, multiPv, timeoutMs }) {
  return new Promise((resolve, reject) => {
    const proc = spawn(STOCKFISH_BIN, [], { stdio: ['pipe', 'pipe', 'pipe'] });
    let buffer = '';
    let settled = false;
    const linesByPv = new Map();

    const timer = setTimeout(() => {
      if (!settled) {
        settled = true;
        proc.kill();
        reject(new Error('Stockfish UCI timeout'));
      }
    }, timeoutMs);

    proc.on('error', (err) => {
      if (!settled) {
        settled = true;
        clearTimeout(timer);
        reject(err);
      }
    });

    proc.stdout.on('data', (chunk) => {
      buffer += chunk.toString('utf8');
      const parts = buffer.split(/\r?\n/);
      buffer = parts.pop() ?? '';

      for (const raw of parts) {
        const parsed = parseUciInfoLine(raw.trim());
        if (parsed) {
          linesByPv.set(parsed.multipv, parsed);
        }
        if (raw.startsWith('bestmove ')) {
          if (!settled) {
            settled = true;
            clearTimeout(timer);
            const bestMove = raw.split(/\s+/)[1] || null;
            const lines = [...linesByPv.values()].sort((a, b) => a.multipv - b.multipv);
            const primary = lines[0];
            proc.stdin.write('quit\n');
            proc.kill();
            resolve({
              engine: 'stockfish-uci',
              bestMove: bestMove === '(none)' ? null : bestMove,
              evalCp: primary?.evalCp ?? 0,
              depth: primary?.depth ?? depth,
              nodes: primary?.nodes ?? 0,
              lines,
            });
          }
        }
      }
    });

    proc.stdin.write('uci\n');
    proc.stdin.write(`setoption name MultiPV value ${multiPv}\n`);
    proc.stdin.write('isready\n');
    proc.stdin.write(`position fen ${fen}\n`);
    proc.stdin.write(`go depth ${depth}\n`);
  });
}

