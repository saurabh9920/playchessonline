/**
 * Post-game fair-play / engine correlation assessment.
 * @param {Array<{ playedMove?: string, bestMove?: string, centipawnLoss?: number }>} moves
 */
export function assessFairPlay(moves = []) {
  if (!moves.length) {
    return {
      totalMoves: 0,
      engineMatchRate: 0,
      avgCentipawnLoss: 0,
      flagged: false,
      reason: 'Insufficient moves',
    };
  }

  let matches = 0;
  let totalLoss = 0;

  for (const m of moves) {
    if (m.playedMove && m.bestMove && m.playedMove === m.bestMove) {
      matches += 1;
    }
    totalLoss += Math.max(0, Number(m.centipawnLoss) || 0);
  }

  const engineMatchRate = Number(((matches / moves.length) * 100).toFixed(1));
  const avgCentipawnLoss = Number((totalLoss / moves.length).toFixed(1));
  const flagged = moves.length >= 15 && engineMatchRate >= 90 && avgCentipawnLoss <= 12;

  return {
    totalMoves: moves.length,
    engineMatchRate,
    avgCentipawnLoss,
    flagged,
    reason: flagged ? 'High top-1 engine correlation with very low centipawn loss' : 'Normal human variance',
  };
}

