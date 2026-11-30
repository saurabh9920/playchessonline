import { Chess } from 'chess.js';
import jwt from 'jsonwebtoken';
import { v4 as uuidv4 } from 'uuid';
import { CONFIG } from '../config.js';
import { db } from '../store/db.js';
import { calculateGlicko2, DEFAULT_GLICKO2 } from '../engines/glicko2.js';
import { calculateElo } from '../engines/elo.js';
import { detectOpening } from '../engines/openingBook.js';
import { validateMovePayload } from '../validation/schemas.js';

export function setupSocketServer(io) {
  const liveGames = new Map(); // gameId -> gameState
  const matchmakingQueue = []; // [{ socketId, userId, username, rating, timeControl, rated, colorPreference, joinedAt }]
  const challenges = new Map(); // code -> { code, creator, timeControl, rated, colorPreference }
  const rematchOffers = new Map(); // gameId -> { requesterId, timeControl, rated }
  const disconnectTimers = new Map(); // `${gameId}:${userId}` -> Timeout
  const puzzleBattleQueue = []; // [{ socketId, userId, username, rating }]
  const liveBattles = new Map(); // battleId -> battleState

  function resolveUserFromSocket(socket) {
    const token = socket.handshake.auth?.token || socket.handshake.query?.token;
    if (token) {
      try {
        const payload = jwt.verify(String(token), CONFIG.JWT_SECRET);
        const user = db.data.users.find((u) => u.id === payload.id && !u.deletedAt);
        if (user && !user.banned) {
          return {
            userId: user.id,
            username: user.username,
            ratings: user.ratings,
            avatar: user.avatar,
            role: user.role,
          };
        }
      } catch {
        // fallback to guest
      }
    }
    return {
      userId: `guest-sock-${socket.id.slice(0, 6)}`,
      username: socket.handshake.auth?.username || `Guest_${socket.id.slice(0, 4)}`,
      ratings: { bullet: 1000, blitz: 1000, rapid: 1000, classical: 1000, daily: 1000 },
      avatar: '♟️',
      role: 'guest',
    };
  }

  function recordGameEvent(game, eventType, payload) {
    game.eventSeq = (game.eventSeq || 0) + 1;
    const seq = game.eventSeq;
    db.query(
      `INSERT INTO game_events (id, game_id, sequence_number, event_type, payload)
       VALUES ($1,$2,$3,$4,$5::jsonb) ON CONFLICT (game_id, sequence_number) DO NOTHING`,
      [`gev-${uuidv4().slice(0, 8)}`, game.id, seq, eventType, JSON.stringify(payload || {})],
    ).catch(() => {});
    return seq;
  }

  async function finishGame(game, result, termination, winner) {
    if (game.finished) return;
    game.finished = true;
    if (game.timerInterval) clearInterval(game.timerInterval);

    for (const color of ['white', 'black']) {
      const key = `${game.id}:${game[color].userId}`;
      if (disconnectTimers.has(key)) {
        clearTimeout(disconnectTimers.get(key));
        disconnectTimers.delete(key);
      }
    }

    let ratingDeltas = { whiteDelta: 0, blackDelta: 0 };

    const whiteUser = db.data.users.find((u) => u.id === game.white.userId);
    const blackUser = db.data.users.find((u) => u.id === game.black.userId);
    const category = game.category || 'rapid';
    const isRated = Boolean(game.rated);

    if (
      isRated &&
      whiteUser &&
      blackUser &&
      whiteUser.role !== 'guest' &&
      blackUser.role !== 'guest' &&
      whiteUser.id !== blackUser.id
    ) {
      const whiteScore = winner === 'white' ? 1 : winner === 'black' ? 0 : 0.5;
      const useGlicko2 = db.data.platformConfig?.glicko2Enabled !== false;

      if (useGlicko2) {
        whiteUser.glicko2 = whiteUser.glicko2 || {};
        blackUser.glicko2 = blackUser.glicko2 || {};

        const wPrev = {
          rating: whiteUser.ratings[category] ?? DEFAULT_GLICKO2.rating,
          rd: whiteUser.glicko2[category]?.rd ?? DEFAULT_GLICKO2.rd,
          volatility: whiteUser.glicko2[category]?.volatility ?? DEFAULT_GLICKO2.volatility,
        };
        const bPrev = {
          rating: blackUser.ratings[category] ?? DEFAULT_GLICKO2.rating,
          rd: blackUser.glicko2[category]?.rd ?? DEFAULT_GLICKO2.rd,
          volatility: blackUser.glicko2[category]?.volatility ?? DEFAULT_GLICKO2.volatility,
        };

        const glickoRes = calculateGlicko2(wPrev, bPrev, whiteScore);
        whiteUser.ratings[category] = glickoRes.white.rating;
        blackUser.ratings[category] = glickoRes.black.rating;
        whiteUser.glicko2[category] = { rd: glickoRes.white.rd, volatility: glickoRes.white.volatility };
        blackUser.glicko2[category] = { rd: glickoRes.black.rd, volatility: glickoRes.black.volatility };
        ratingDeltas = { whiteDelta: glickoRes.white.delta, blackDelta: glickoRes.black.delta };

        await db.query(
          `INSERT INTO rating_history (id, user_id, game_id, rating_type, old_rating, new_rating, rating_deviation, volatility, delta)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9), ($10,$11,$12,$13,$14,$15,$16,$17,$18)`,
          [
            `rh-${uuidv4().slice(0, 8)}`, whiteUser.id, game.id, category, wPrev.rating, glickoRes.white.rating, glickoRes.white.rd, glickoRes.white.volatility, glickoRes.white.delta,
            `rh-${uuidv4().slice(0, 8)}`, blackUser.id, game.id, category, bPrev.rating, glickoRes.black.rating, glickoRes.black.rd, glickoRes.black.volatility, glickoRes.black.delta,
          ],
        ).catch((err) => console.error('rating_history insert error:', err.message));
      } else {
        const wRating = whiteUser.ratings[category] ?? 1200;
        const bRating = blackUser.ratings[category] ?? 1200;
        const eloRes = calculateElo(wRating, bRating, whiteScore);
        whiteUser.ratings[category] = eloRes.whiteRating;
        blackUser.ratings[category] = eloRes.blackRating;
        ratingDeltas = { whiteDelta: eloRes.whiteDelta, blackDelta: eloRes.blackDelta };
      }

      if (winner === 'white') {
        whiteUser.stats.wins += 1;
        blackUser.stats.losses += 1;
      } else if (winner === 'black') {
        blackUser.stats.wins += 1;
        whiteUser.stats.losses += 1;
      } else {
        whiteUser.stats.draws += 1;
        blackUser.stats.draws += 1;
      }
    }

    const sanMoves = game.moves.map((m) => m.san);
    const opening = detectOpening(sanMoves);
    const savedGame = {
      id: game.id,
      whiteId: game.white.userId,
      whiteUsername: game.white.username,
      whiteRating: game.white.rating,
      blackId: game.black.userId,
      blackUsername: game.black.username,
      blackRating: game.black.rating,
      timeControl: game.timeControl,
      category,
      rated: isRated,
      isBotGame: false,
      status: 'completed',
      result,
      termination,
      winner,
      initialFen: 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      pgn: game.chess.pgn(),
      fen: game.chess.fen(),
      openingEco: opening.eco,
      openingName: opening.name,
      moves: sanMoves,
      currentVersion: game.moves.length,
      createdAt: game.createdAt,
      completedAt: new Date().toISOString(),
    };

    db.data.games.unshift(savedGame);
    await db.save();

    const seq = recordGameEvent(game, 'game_over', { result, termination, winner, ratingDeltas });
    liveGames.delete(game.id);

    io.to(game.id).emit('game_over', {
      gameId: game.id,
      sequenceNumber: seq,
      result,
      termination,
      winner,
      pgn: savedGame.pgn,
      fen: savedGame.fen,
      opening,
      ratingDeltas,
    });
  }

  function pickColors(playerA, playerB) {
    if (playerA.colorPreference === 'white' && playerB.colorPreference !== 'white') {
      return { white: playerA, black: playerB };
    }
    if (playerA.colorPreference === 'black' && playerB.colorPreference !== 'black') {
      return { white: playerB, black: playerA };
    }
    if (playerB.colorPreference === 'white' && playerA.colorPreference !== 'white') {
      return { white: playerB, black: playerA };
    }
    if (playerB.colorPreference === 'black' && playerA.colorPreference !== 'black') {
      return { white: playerA, black: playerB };
    }
    const aIsWhite = Math.random() >= 0.5;
    return { white: aIsWhite ? playerA : playerB, black: aIsWhite ? playerB : playerA };
  }

  function startMatch(playerA, playerB, timeControlKey, rated = true) {
    const tc = CONFIG.TIME_CONTROLS[timeControlKey] || CONFIG.TIME_CONTROLS['10+0'];
    const { white, black } = pickColors(playerA, playerB);

    const gameId = `live-${uuidv4().slice(0, 8)}`;
    const chess = new Chess();

    const game = {
      id: gameId,
      chess,
      timeControl: timeControlKey,
      category: tc.category,
      rated: Boolean(rated),
      incrementMs: tc.incrementMs,
      white: { ...white, timeMs: tc.initialMs, connected: true },
      black: { ...black, timeMs: tc.initialMs, connected: true },
      turn: 'w',
      lastTickAt: Date.now(),
      moves: [],
      eventSeq: 0,
      drawOfferBy: null,
      finished: false,
      createdAt: new Date().toISOString(),
      timerInterval: null,
    };

    liveGames.set(gameId, game);

    db.query(
      `INSERT INTO games (id, white_id, white_username, white_rating, black_id, black_username, black_rating, time_control, category, rated, status, fen)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,'active',$11) ON CONFLICT (id) DO NOTHING`,
      [gameId, white.userId, white.username, white.rating, black.userId, black.username, black.rating, timeControlKey, tc.category, game.rated, chess.fen()],
    ).catch(() => {});

    for (const [color, p] of [['white', white], ['black', black]]) {
      db.query(
        `INSERT INTO game_participants (id, game_id, user_id, color, connection_status)
         VALUES ($1,$2,$3,$4,'connected') ON CONFLICT (game_id, user_id) DO NOTHING`,
        [`gp-${uuidv4().slice(0, 8)}`, gameId, p.userId, color],
      ).catch(() => {});
    }

    const sockW = io.sockets.sockets.get(white.socketId);
    const sockB = io.sockets.sockets.get(black.socketId);
    sockW?.join(gameId);
    sockB?.join(gameId);

    const payload = {
      gameId,
      timeControl: timeControlKey,
      category: tc.category,
      rated: game.rated,
      fen: chess.fen(),
      currentVersion: 0,
      white: {
        userId: white.userId,
        username: white.username,
        rating: white.rating,
        avatar: white.avatar,
        timeMs: game.white.timeMs,
      },
      black: {
        userId: black.userId,
        username: black.username,
        rating: black.rating,
        avatar: black.avatar,
        timeMs: game.black.timeMs,
      },
    };

    sockW?.emit('match_found', { ...payload, yourColor: 'white' });
    sockB?.emit('match_found', { ...payload, yourColor: 'black' });

    game.timerInterval = setInterval(() => {
      if (game.finished) return;
      const now = Date.now();
      const elapsed = now - game.lastTickAt;
      game.lastTickAt = now;

      if (game.moves.length > 0) {
        if (game.chess.turn() === 'w') {
          game.white.timeMs = Math.max(0, game.white.timeMs - elapsed);
          if (game.white.timeMs === 0) {
            finishGame(game, '0-1', 'timeout', 'black');
            return;
          }
        } else {
          game.black.timeMs = Math.max(0, game.black.timeMs - elapsed);
          if (game.black.timeMs === 0) {
            finishGame(game, '1-0', 'timeout', 'white');
            return;
          }
        }
      }

      io.to(gameId).emit('clock_sync', {
        gameId,
        whiteTimeMs: game.white.timeMs,
        blackTimeMs: game.black.timeMs,
      });
    }, 500);
  }

  function findOpponentInQueue(entry) {
    const now = Date.now();
    return matchmakingQueue.findIndex((q) => {
      if (q.timeControl !== entry.timeControl) return false;
      if (q.rated !== entry.rated) return false;
      if (q.userId === entry.userId) return false;
      const waitSec = Math.max((now - q.joinedAt) / 1000, (now - entry.joinedAt) / 1000);
      const allowedDiff = Math.min(800, 150 + waitSec * 25);
      return Math.abs(q.rating - entry.rating) <= allowedDiff;
    });
  }

  io.on('connection', (socket) => {
    const playerInfo = resolveUserFromSocket(socket);

    socket.on('find_match', ({ timeControl = '10+0', rated = true, colorPreference = 'random' } = {}) => {
      const tc = CONFIG.TIME_CONTROLS[timeControl] || CONFIG.TIME_CONTROLS['10+0'];
      const rating = playerInfo.ratings?.[tc.category] || 1200;

      const existingIdx = matchmakingQueue.findIndex((q) => q.socketId === socket.id);
      if (existingIdx !== -1) matchmakingQueue.splice(existingIdx, 1);

      const entry = {
        socketId: socket.id,
        userId: playerInfo.userId,
        username: playerInfo.username,
        avatar: playerInfo.avatar,
        rating,
        timeControl,
        rated: Boolean(rated) && playerInfo.role !== 'guest',
        colorPreference: ['white', 'black', 'random'].includes(colorPreference) ? colorPreference : 'random',
        joinedAt: Date.now(),
      };

      const opponentIdx = findOpponentInQueue(entry);
      if (opponentIdx !== -1) {
        const opponent = matchmakingQueue.splice(opponentIdx, 1)[0];
        startMatch(opponent, entry, timeControl, entry.rated);
      } else {
        matchmakingQueue.push(entry);
        socket.emit('queue_joined', { timeControl, rated: entry.rated, position: matchmakingQueue.length });
      }
    });

    socket.on('cancel_match', () => {
      const idx = matchmakingQueue.findIndex((q) => q.socketId === socket.id);
      if (idx !== -1) matchmakingQueue.splice(idx, 1);
      socket.emit('queue_cancelled');
    });

    socket.on('create_challenge', ({ timeControl = '10+0', rated = false, colorPreference = 'random' } = {}) => {
      const tc = CONFIG.TIME_CONTROLS[timeControl] || CONFIG.TIME_CONTROLS['10+0'];
      const code = Math.random().toString(36).substring(2, 8).toUpperCase();
      challenges.set(code, {
        code,
        timeControl,
        rated: Boolean(rated),
        creator: {
          socketId: socket.id,
          userId: playerInfo.userId,
          username: playerInfo.username,
          avatar: playerInfo.avatar,
          rating: playerInfo.ratings?.[tc.category] || 1200,
          colorPreference,
        },
      });
      socket.emit('challenge_created', { code, timeControl, rated: Boolean(rated) });
    });

    socket.on('join_challenge', ({ code } = {}) => {
      const entry = challenges.get(String(code || '').trim().toUpperCase());
      if (!entry) {
        return socket.emit('challenge_error', { error: 'Challenge code not found or expired' });
      }
      challenges.delete(entry.code);
      const tc = CONFIG.TIME_CONTROLS[entry.timeControl] || CONFIG.TIME_CONTROLS['10+0'];
      const joiner = {
        socketId: socket.id,
        userId: playerInfo.userId,
        username: playerInfo.username,
        avatar: playerInfo.avatar,
        rating: playerInfo.ratings?.[tc.category] || 1200,
        colorPreference: 'random',
      };
      startMatch(entry.creator, joiner, entry.timeControl, entry.rated);
    });

    socket.on('rejoin_game', ({ gameId } = {}) => {
      const game = liveGames.get(gameId);
      if (!game || game.finished) {
        return socket.emit('rejoin_error', { error: 'Live game not found or already finished' });
      }

      const color =
        game.white.userId === playerInfo.userId
          ? 'white'
          : game.black.userId === playerInfo.userId
            ? 'black'
            : null;
      if (!color) {
        return socket.emit('rejoin_error', { error: 'You are not a participant in this game' });
      }

      game[color].socketId = socket.id;
      game[color].connected = true;
      const timerKey = `${gameId}:${playerInfo.userId}`;
      if (disconnectTimers.has(timerKey)) {
        clearTimeout(disconnectTimers.get(timerKey));
        disconnectTimers.delete(timerKey);
      }

      socket.join(gameId);
      db.query(
        `UPDATE game_participants SET connection_status = 'connected' WHERE game_id = $1 AND user_id = $2`,
        [gameId, playerInfo.userId],
      ).catch(() => {});

      socket.emit('game_rejoined', {
        gameId,
        yourColor: color,
        fen: game.chess.fen(),
        pgn: game.chess.pgn(),
        currentVersion: game.moves.length,
        moves: game.moves.map((m) => m.san),
        whiteTimeMs: game.white.timeMs,
        blackTimeMs: game.black.timeMs,
        white: { userId: game.white.userId, username: game.white.username, rating: game.white.rating },
        black: { userId: game.black.userId, username: game.black.username, rating: game.black.rating },
      });
    });

    socket.on('make_move', (payload = {}) => {
      const parsed = validateMovePayload(payload);
      if (!parsed.ok) {
        return socket.emit('move_rejected', { error: parsed.errors.join('; ') });
      }
      const { gameId, from, to, promotion = 'q', expectedVersion } = parsed.data;
      const game = liveGames.get(gameId);
      if (!game || game.finished) return;

      if (expectedVersion !== undefined && expectedVersion !== game.moves.length) {
        return socket.emit('move_rejected', {
          error: 'Stale game version',
          currentVersion: game.moves.length,
        });
      }

      const turnColor = game.chess.turn() === 'w' ? 'white' : 'black';
      const activePlayer = game[turnColor];
      if (activePlayer.socketId !== socket.id && activePlayer.userId !== playerInfo.userId) {
        return socket.emit('move_rejected', { error: 'Not your turn' });
      }

      const fenBefore = game.chess.fen();
      try {
        const move = game.chess.move({ from, to, promotion });
        if (!move) return socket.emit('move_rejected', { error: 'Illegal move' });

        if (game.moves.length > 0) {
          activePlayer.timeMs += game.incrementMs;
        }
        game.lastTickAt = Date.now();
        game.drawOfferBy = null;
        const ply = game.moves.length + 1;
        const moveNumber = Math.floor((ply - 1) / 2) + 1;
        const fenAfter = game.chess.fen();
        const uci = `${move.from}${move.to}${move.promotion || ''}`;

        game.moves.push({
          ply,
          from: move.from,
          to: move.to,
          san: move.san,
          uci,
          promotion: move.promotion,
          fen: fenAfter,
        });

        db.query(
          `INSERT INTO game_moves (id, game_id, ply, move_number, player_color, uci, san, fen_before, fen_after, clock_remaining_ms)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) ON CONFLICT (game_id, ply) DO NOTHING`,
          [`gm-${uuidv4().slice(0, 8)}`, gameId, ply, moveNumber, turnColor, uci, move.san, fenBefore, fenAfter, activePlayer.timeMs],
        ).catch(() => {});

        const seq = recordGameEvent(game, 'move_made', { ply, uci, san: move.san, turnColor });

        io.to(gameId).emit('move_made', {
          gameId,
          sequenceNumber: seq,
          currentVersion: game.moves.length,
          move: {
            from: move.from,
            to: move.to,
            san: move.san,
            uci,
            promotion: move.promotion,
          },
          fen: fenAfter,
          pgn: game.chess.pgn(),
          turn: game.chess.turn() === 'w' ? 'white' : 'black',
          inCheck: game.chess.inCheck(),
          whiteTimeMs: game.white.timeMs,
          blackTimeMs: game.black.timeMs,
        });

        if (game.chess.isCheckmate()) {
          finishGame(game, turnColor === 'white' ? '1-0' : '0-1', 'checkmate', turnColor);
        } else if (game.chess.isStalemate()) {
          finishGame(game, '1/2-1/2', 'stalemate', null);
        } else if (game.chess.isThreefoldRepetition()) {
          finishGame(game, '1/2-1/2', 'threefold repetition', null);
        } else if (game.chess.isInsufficientMaterial()) {
          finishGame(game, '1/2-1/2', 'insufficient material', null);
        } else if (game.chess.isDraw()) {
          finishGame(game, '1/2-1/2', 'draw', null);
        }
      } catch (err) {
        socket.emit('move_rejected', { error: err.message });
      }
    });

    socket.on('claim_draw', ({ gameId } = {}) => {
      const game = liveGames.get(gameId);
      if (!game || game.finished) return;
      if (game.chess.isThreefoldRepetition()) {
        return finishGame(game, '1/2-1/2', 'threefold repetition claim', null);
      }
      if (game.chess.isDraw()) {
        return finishGame(game, '1/2-1/2', '50-move draw claim', null);
      }
      socket.emit('draw_claim_rejected', { error: 'Position is not eligible for draw claim' });
    });

    socket.on('resign', ({ gameId } = {}) => {
      const game = liveGames.get(gameId);
      if (!game || game.finished) return;
      const isWhite = game.white.socketId === socket.id || game.white.userId === playerInfo.userId;
      const winner = isWhite ? 'black' : 'white';
      finishGame(game, winner === 'white' ? '1-0' : '0-1', 'resignation', winner);
    });

    socket.on('offer_draw', ({ gameId } = {}) => {
      const game = liveGames.get(gameId);
      if (!game || game.finished) return;
      const color = game.white.socketId === socket.id || game.white.userId === playerInfo.userId ? 'white' : 'black';
      game.drawOfferBy = color;
      io.to(gameId).emit('draw_offered', { gameId, by: color });
    });

    socket.on('respond_draw', ({ gameId, accept } = {}) => {
      const game = liveGames.get(gameId);
      if (!game || game.finished || !game.drawOfferBy) return;
      if (accept) {
        finishGame(game, '1/2-1/2', 'agreement', null);
      } else {
        game.drawOfferBy = null;
        io.to(gameId).emit('draw_declined', { gameId });
      }
    });

    socket.on('rematch_request', ({ gameId } = {}) => {
      const prev = db.data.games.find((g) => g.id === gameId);
      if (!prev) return;
      rematchOffers.set(gameId, {
        requesterId: playerInfo.userId,
        requesterSocketId: socket.id,
        timeControl: prev.timeControl,
        rated: prev.rated,
      });
      io.to(gameId).emit('rematch_offered', { gameId, byUserId: playerInfo.userId, byUsername: playerInfo.username });
    });

    socket.on('rematch_accept', ({ gameId } = {}) => {
      const offer = rematchOffers.get(gameId);
      if (!offer || offer.requesterId === playerInfo.userId) return;
      rematchOffers.delete(gameId);
      const tc = CONFIG.TIME_CONTROLS[offer.timeControl] || CONFIG.TIME_CONTROLS['10+0'];
      const reqUser = db.data.users.find((u) => u.id === offer.requesterId);
      startMatch(
        {
          socketId: offer.requesterSocketId,
          userId: offer.requesterId,
          username: reqUser?.username || 'Player',
          avatar: reqUser?.avatar || '♟️',
          rating: reqUser?.ratings?.[tc.category] || 1200,
          colorPreference: 'random',
        },
        {
          socketId: socket.id,
          userId: playerInfo.userId,
          username: playerInfo.username,
          avatar: playerInfo.avatar,
          rating: playerInfo.ratings?.[tc.category] || 1200,
          colorPreference: 'random',
        },
        offer.timeControl,
        offer.rated,
      );
    });

    socket.on('send_chat', ({ gameId, message } = {}) => {
      if (!gameId || !message) return;
      io.to(gameId).emit('chat_message', {
        gameId,
        sender: playerInfo.username,
        message: String(message).slice(0, 300),
        timestamp: new Date().toISOString(),
      });
    });

    socket.on('spectate_game', ({ gameId } = {}) => {
      const game = liveGames.get(gameId);
      if (!game) return socket.emit('spectate_error', { error: 'Game not found' });
      socket.join(gameId);
      socket.emit('spectate_state', {
        gameId: game.id,
        fen: game.chess.fen(),
        pgn: game.chess.pgn(),
        white: game.white,
        black: game.black,
        timeControl: game.timeControl,
        moves: game.moves,
      });
    });

    // Real-time 1v1 Puzzle Battle (PUZZLE-04)
    socket.on('puzzle_battle:find', () => {
      const existing = puzzleBattleQueue.findIndex((q) => q.socketId === socket.id);
      if (existing !== -1) puzzleBattleQueue.splice(existing, 1);

      const oppIdx = puzzleBattleQueue.findIndex((q) => q.userId !== playerInfo.userId);
      const entry = {
        socketId: socket.id,
        userId: playerInfo.userId,
        username: playerInfo.username,
        rating: playerInfo.ratings?.puzzle || 1200,
      };

      if (oppIdx === -1) {
        puzzleBattleQueue.push(entry);
        return socket.emit('puzzle_battle:queued', { position: puzzleBattleQueue.length });
      }

      const opp = puzzleBattleQueue.splice(oppIdx, 1)[0];
      const battleId = `pb-${uuidv4().slice(0, 8)}`;
      const puzzles = [...db.data.puzzles].sort(() => Math.random() - 0.5).slice(0, 10);
      const battle = {
        id: battleId,
        durationMs: 180_000,
        endsAt: Date.now() + 180_000,
        puzzles,
        players: {
          [opp.userId]: { ...opp, score: 0, mistakes: 0 },
          [entry.userId]: { ...entry, score: 0, mistakes: 0 },
        },
        finished: false,
      };
      liveBattles.set(battleId, battle);

      io.sockets.sockets.get(opp.socketId)?.join(battleId);
      socket.join(battleId);

      io.to(battleId).emit('puzzle_battle:started', {
        battleId,
        durationMs: battle.durationMs,
        puzzles: puzzles.map((p) => ({ id: p.id, fen: p.fen, rating: p.rating, theme: p.theme, moves: p.moves })),
        players: Object.values(battle.players),
      });

      setTimeout(() => {
        const b = liveBattles.get(battleId);
        if (!b || b.finished) return;
        b.finished = true;
        const list = Object.values(b.players).sort((a, z) => z.score - a.score);
        io.to(battleId).emit('puzzle_battle:finished', {
          battleId,
          standings: list,
          winnerId: list[0]?.score === list[1]?.score ? null : list[0]?.userId,
        });
        liveBattles.delete(battleId);
      }, battle.durationMs);
    });

    socket.on('puzzle_battle:solve', ({ battleId, correct } = {}) => {
      const battle = liveBattles.get(battleId);
      if (!battle || battle.finished) return;
      const p = battle.players[playerInfo.userId];
      if (!p) return;
      if (correct) p.score += 1;
      else p.mistakes += 1;

      io.to(battleId).emit('puzzle_battle:score', {
        battleId,
        players: Object.values(battle.players),
      });

      if (p.mistakes >= 3) {
        battle.finished = true;
        const list = Object.values(battle.players).sort((a, z) => z.score - a.score);
        io.to(battleId).emit('puzzle_battle:finished', {
          battleId,
          standings: list,
          winnerId: list[0]?.score === list[1]?.score ? null : list[0]?.userId,
        });
        liveBattles.delete(battleId);
      }
    });

    socket.on('puzzle_battle:cancel', () => {
      const idx = puzzleBattleQueue.findIndex((q) => q.socketId === socket.id);
      if (idx !== -1) puzzleBattleQueue.splice(idx, 1);
      socket.emit('puzzle_battle:cancelled');
    });

    socket.on('disconnect', () => {
      const qIdx = matchmakingQueue.findIndex((q) => q.socketId === socket.id);
      if (qIdx !== -1) matchmakingQueue.splice(qIdx, 1);

      const pbIdx = puzzleBattleQueue.findIndex((q) => q.socketId === socket.id);
      if (pbIdx !== -1) puzzleBattleQueue.splice(pbIdx, 1);

      for (const game of liveGames.values()) {
        if (game.finished) continue;
        const color =
          game.white.socketId === socket.id
            ? 'white'
            : game.black.socketId === socket.id
              ? 'black'
              : null;
        if (!color) continue;

        game[color].connected = false;
        db.query(
          `UPDATE game_participants SET connection_status = 'disconnected' WHERE game_id = $1 AND user_id = $2`,
          [game.id, game[color].userId],
        ).catch(() => {});
        io.to(game.id).emit('opponent_disconnected', { gameId: game.id, color, graceSeconds: 30 });

        const timerKey = `${game.id}:${game[color].userId}`;
        if (!disconnectTimers.has(timerKey)) {
          disconnectTimers.set(
            timerKey,
            setTimeout(() => {
              disconnectTimers.delete(timerKey);
              if (!game.finished && !game[color].connected) {
                const winner = color === 'white' ? 'black' : 'white';
                finishGame(game, winner === 'white' ? '1-0' : '0-1', 'abandoned', winner);
              }
            }, 30_000),
          );
        }
      }
    });
  });

  return { liveGames, matchmakingQueue };
}
