/**
 * Calculates updated Elo ratings for White and Black.
 * @param {number} whiteRating
 * @param {number} blackRating
 * @param {number} whiteScore 1 = white win, 0.5 = draw, 0 = black win
 * @param {number} whiteGames
 * @param {number} blackGames
 */
export function calculateElo(whiteRating, blackRating, whiteScore, whiteGames = 20, blackGames = 20) {
  const kWhite = whiteGames < 10 ? 40 : whiteRating >= 2400 ? 16 : 24;
  const kBlack = blackGames < 10 ? 40 : blackRating >= 2400 ? 16 : 24;

  const expectedWhite = 1 / (1 + Math.pow(10, (blackRating - whiteRating) / 400));
  const expectedBlack = 1 - expectedWhite;

  const blackScore = 1 - whiteScore;

  const newWhite = Math.max(100, Math.round(whiteRating + kWhite * (whiteScore - expectedWhite)));
  const newBlack = Math.max(100, Math.round(blackRating + kBlack * (blackScore - expectedBlack)));

  return {
    whiteRating: newWhite,
    blackRating: newBlack,
    whiteDelta: newWhite - whiteRating,
    blackDelta: newBlack - blackRating,
  };
}

