/**
 * Glicko-2 rating system implementation (Mark Glickman).
 * Scale factor: 173.7178 (converts between Glicko-1/Elo scale and Glicko-2 internal scale).
 */
const GLICKO2_SCALE = 173.7178;
const TAU = 0.5;
const CONVERGENCE_TOLERANCE = 1e-6;

export const DEFAULT_GLICKO2 = Object.freeze({
  rating: 1200,
  rd: 350,
  volatility: 0.06,
});

function g(phi) {
  return 1 / Math.sqrt(1 + (3 * phi * phi) / (Math.PI * Math.PI));
}

function E(mu, muJ, phiJ) {
  return 1 / (1 + Math.exp(-g(phiJ) * (mu - muJ)));
}

function updateSinglePlayer(player, opponent, score) {
  const mu = (player.rating - 1500) / GLICKO2_SCALE;
  const phi = player.rd / GLICKO2_SCALE;
  const sigma = player.volatility;

  const muJ = (opponent.rating - 1500) / GLICKO2_SCALE;
  const phiJ = opponent.rd / GLICKO2_SCALE;

  const gPhiJ = g(phiJ);
  const eVal = E(mu, muJ, phiJ);

  const v = 1 / (gPhiJ * gPhiJ * eVal * (1 - eVal));
  const delta = v * gPhiJ * (score - eVal);

  const a = Math.log(sigma * sigma);
  const f = (x) => {
    const ex = Math.exp(x);
    const d2 = delta * delta;
    const phi2 = phi * phi;
    const num1 = ex * (d2 - phi2 - v - ex);
    const den1 = 2 * Math.pow(phi2 + v + ex, 2);
    return num1 / den1 - (x - a) / (TAU * TAU);
  };

  let A = a;
  let B;
  if (delta * delta > phi * phi + v) {
    B = Math.log(delta * delta - phi * phi - v);
  } else {
    let k = 1;
    while (f(a - k * TAU) < 0) {
      k += 1;
    }
    B = a - k * TAU;
  }

  let fA = f(A);
  let fB = f(B);
  while (Math.abs(B - A) > CONVERGENCE_TOLERANCE) {
    const C = A + ((A - B) * fA) / (fB - fA);
    const fC = f(C);
    if (fC * fB <= 0) {
      A = B;
      fA = fB;
    } else {
      fA /= 2;
    }
    B = C;
    fB = fC;
  }

  const newSigma = Math.exp(A / 2);
  const phiStar = Math.sqrt(phi * phi + newSigma * newSigma);
  const newPhi = 1 / Math.sqrt(1 / (phiStar * phiStar) + 1 / v);
  const newMu = mu + newPhi * newPhi * gPhiJ * (score - eVal);

  const newRating = Math.max(100, Math.round(GLICKO2_SCALE * newMu + 1500));
  const newRd = Math.max(30, Math.min(350, Number((GLICKO2_SCALE * newPhi).toFixed(2))));

  return {
    rating: newRating,
    rd: newRd,
    volatility: Number(newSigma.toFixed(6)),
    delta: newRating - Math.round(player.rating),
  };
}

/**
 * Calculates updated Glicko-2 ratings for White and Black.
 * @param {{ rating: number, rd?: number, volatility?: number }} white
 * @param {{ rating: number, rd?: number, volatility?: number }} black
 * @param {number} whiteScore 1 = white win, 0.5 = draw, 0 = black win
 */
export function calculateGlicko2(white, black, whiteScore) {
  const w = {
    rating: white.rating ?? DEFAULT_GLICKO2.rating,
    rd: white.rd ?? DEFAULT_GLICKO2.rd,
    volatility: white.volatility ?? DEFAULT_GLICKO2.volatility,
  };
  const b = {
    rating: black.rating ?? DEFAULT_GLICKO2.rating,
    rd: black.rd ?? DEFAULT_GLICKO2.rd,
    volatility: black.volatility ?? DEFAULT_GLICKO2.volatility,
  };

  return {
    white: updateSinglePlayer(w, b, whiteScore),
    black: updateSinglePlayer(b, w, 1 - whiteScore),
  };
}

