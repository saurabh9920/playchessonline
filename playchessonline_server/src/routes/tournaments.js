import { Router } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { optionalAuth, requireAuth, requireRole } from '../middleware/auth.js';
import { db } from '../store/db.js';

const router = Router();

function mapTournamentRow(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    format: row.format,
    timeControl: row.time_control,
    status: row.status,
    maxPlayers: row.max_players,
    totalRounds: row.total_rounds || 5,
    currentRound: row.current_round || 0,
    participants: row.participants || [],
    startAt: row.start_at instanceof Date ? row.start_at.toISOString() : row.start_at,
  };
}

function generateSwissPairings(tournament, roundNumber) {
  const sorted = [...tournament.participants].sort((a, b) => (b.score || 0) - (a.score || 0));
  const pairings = [];
  for (let i = 0; i + 1 < sorted.length; i += 2) {
    const p1 = sorted[i];
    const p2 = sorted[i + 1];
    const swap = roundNumber % 2 === 0;
    const white = swap ? p2 : p1;
    const black = swap ? p1 : p2;
    pairings.push({
      id: `pair-${uuidv4().slice(0, 8)}`,
      tournamentId: tournament.id,
      roundNumber,
      gameId: null,
      whiteUserId: white.userId,
      whiteUsername: white.username,
      blackUserId: black.userId,
      blackUsername: black.username,
      result: '*',
    });
  }
  return pairings;
}

router.get('/', optionalAuth, async (req, res) => {
  const { status } = req.query;
  const r = status
    ? await db.query('SELECT * FROM tournaments WHERE status = $1 ORDER BY start_at DESC', [status])
    : await db.query('SELECT * FROM tournaments ORDER BY start_at DESC');
  res.json({ tournaments: r.rows.map(mapTournamentRow) });
});

router.get('/:id', async (req, res) => {
  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);

  const pRes = await db.query(
    'SELECT * FROM tournament_pairings WHERE tournament_id = $1 ORDER BY round_number DESC, created_at ASC',
    [tournament.id],
  );
  const standings = [...tournament.participants].sort((a, b) => (b.score || 0) - (a.score || 0));
  res.json({ tournament, pairings: pRes.rows, standings });
});

router.get('/:id/standings', async (req, res) => {
  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);
  const standings = [...tournament.participants].sort((a, b) => (b.score || 0) - (a.score || 0));
  res.json({ tournamentId: tournament.id, currentRound: tournament.currentRound, standings });
});

router.post('/', requireRole('admin', 'super_admin', 'tournament_organizer'), async (req, res) => {
  const {
    name,
    description = '',
    format = 'swiss',
    timeControl = '5+0',
    maxPlayers = 64,
    totalRounds = 5,
    startAt,
  } = req.body || {};
  if (!name) return res.status(400).json({ error: 'name is required' });

  const tournament = {
    id: `tour-${uuidv4().slice(0, 8)}`,
    name: String(name).trim(),
    description: String(description).trim(),
    format: ['swiss', 'arena'].includes(format) ? format : 'swiss',
    timeControl,
    status: 'upcoming',
    maxPlayers: Math.max(2, Number(maxPlayers) || 64),
    totalRounds: Math.max(1, Number(totalRounds) || 5),
    currentRound: 0,
    participants: [],
    startAt: startAt || new Date(Date.now() + 3_600_000).toISOString(),
  };

  await db.query(
    `INSERT INTO tournaments (id, name, description, format, time_control, status, max_players, total_rounds, current_round, participants, start_at)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10::jsonb,$11)`,
    [
      tournament.id,
      tournament.name,
      tournament.description,
      tournament.format,
      tournament.timeControl,
      tournament.status,
      tournament.maxPlayers,
      tournament.totalRounds,
      tournament.currentRound,
      JSON.stringify(tournament.participants),
      tournament.startAt,
    ],
  );
  res.status(201).json({ tournament });
});

router.post('/:id/register', requireAuth, async (req, res) => {
  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);

  if (tournament.status !== 'upcoming') {
    return res.status(409).json({ error: 'Registration is closed for this tournament' });
  }
  if (tournament.participants.length >= tournament.maxPlayers) {
    return res.status(409).json({ error: 'Tournament is full' });
  }
  if (!tournament.participants.some((p) => p.userId === req.user.id)) {
    tournament.participants.push({
      userId: req.user.id,
      username: req.user.username,
      score: 0,
      wins: 0,
      draws: 0,
      losses: 0,
      registeredAt: new Date().toISOString(),
    });
    await db.query('UPDATE tournaments SET participants = $1::jsonb WHERE id = $2', [
      JSON.stringify(tournament.participants),
      tournament.id,
    ]);
  }
  res.json({ tournament });
});

router.post('/:id/withdraw', requireAuth, async (req, res) => {
  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);

  tournament.participants = tournament.participants.filter((p) => p.userId !== req.user.id);
  await db.query('UPDATE tournaments SET participants = $1::jsonb WHERE id = $2', [
    JSON.stringify(tournament.participants),
    tournament.id,
  ]);
  res.json({ tournament });
});

async function advanceRound(req, res) {
  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);

  if (tournament.participants.length < 2) {
    return res.status(400).json({ error: 'At least 2 registered players are required to pair a round' });
  }

  const nextRound = (tournament.currentRound || 0) + 1;
  if (nextRound > tournament.totalRounds) {
    tournament.status = 'completed';
    await db.query(`UPDATE tournaments SET status = 'completed' WHERE id = $1`, [tournament.id]);
    return res.json({ tournament, pairings: [], completed: true });
  }

  tournament.status = 'active';
  tournament.currentRound = nextRound;
  const pairings = generateSwissPairings(tournament, nextRound);

  await db.query(`UPDATE tournaments SET status = 'active', current_round = $1 WHERE id = $2`, [
    nextRound,
    tournament.id,
  ]);
  await db.query(
    `INSERT INTO tournament_rounds (id, tournament_id, round_number, status)
     VALUES ($1,$2,$3,'active') ON CONFLICT (tournament_id, round_number) DO NOTHING`,
    [`tr-${uuidv4().slice(0, 8)}`, tournament.id, nextRound],
  );
  for (const p of pairings) {
    await db.query(
      `INSERT INTO tournament_pairings (id, tournament_id, round_number, white_user_id, white_username, black_user_id, black_username, result)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
      [p.id, p.tournamentId, p.roundNumber, p.whiteUserId, p.whiteUsername, p.blackUserId, p.blackUsername, p.result],
    );
  }

  res.json({ tournament, roundNumber: nextRound, pairings });
}

router.post('/:id/start', requireRole('admin', 'super_admin', 'tournament_organizer'), advanceRound);
router.post('/:id/next-round', requireRole('admin', 'super_admin', 'tournament_organizer'), advanceRound);

router.post('/:id/pairings/:pairingId/result', requireAuth, async (req, res) => {
  const { result } = req.body || {};
  if (!['1-0', '0-1', '1/2-1/2'].includes(result)) {
    return res.status(400).json({ error: 'result must be 1-0, 0-1, or 1/2-1/2' });
  }

  const tRes = await db.query('SELECT * FROM tournaments WHERE id = $1', [req.params.id]);
  if (!tRes.rows[0]) return res.status(404).json({ error: 'Tournament not found' });
  const tournament = mapTournamentRow(tRes.rows[0]);

  const pRes = await db.query(
    'SELECT * FROM tournament_pairings WHERE id = $1 AND tournament_id = $2',
    [req.params.pairingId, tournament.id],
  );
  const row = pRes.rows[0];
  if (!row) return res.status(404).json({ error: 'Pairing not found' });
  if (row.result !== '*') return res.status(409).json({ error: 'Result already recorded' });

  const whiteP = tournament.participants.find((p) => p.userId === row.white_user_id);
  const blackP = tournament.participants.find((p) => p.userId === row.black_user_id);

  if (result === '1-0') {
    if (whiteP) { whiteP.score = (whiteP.score || 0) + 1; whiteP.wins = (whiteP.wins || 0) + 1; }
    if (blackP) { blackP.losses = (blackP.losses || 0) + 1; }
  } else if (result === '0-1') {
    if (blackP) { blackP.score = (blackP.score || 0) + 1; blackP.wins = (blackP.wins || 0) + 1; }
    if (whiteP) { whiteP.losses = (whiteP.losses || 0) + 1; }
  } else {
    if (whiteP) { whiteP.score = (whiteP.score || 0) + 0.5; whiteP.draws = (whiteP.draws || 0) + 1; }
    if (blackP) { blackP.score = (blackP.score || 0) + 0.5; blackP.draws = (blackP.draws || 0) + 1; }
  }

  await db.query('UPDATE tournament_pairings SET result = $1 WHERE id = $2', [result, row.id]);
  await db.query('UPDATE tournaments SET participants = $1::jsonb WHERE id = $2', [
    JSON.stringify(tournament.participants),
    tournament.id,
  ]);

  res.json({
    pairing: { ...row, result },
    standings: [...tournament.participants].sort((a, b) => (b.score || 0) - (a.score || 0)),
  });
});

export default router;
