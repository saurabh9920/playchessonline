/**
 * Request & socket payload validators.
 */

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const USERNAME_RE = /^[a-zA-Z0-9_]{3,24}$/;

export function validateRegisterBody(body) {
  const errors = [];
  const username = typeof body?.username === 'string' ? body.username.trim() : '';
  const email = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  const password = typeof body?.password === 'string' ? body.password : '';
  const country = typeof body?.country === 'string' ? body.country.trim().toUpperCase().slice(0, 4) : 'US';

  if (!USERNAME_RE.test(username)) {
    errors.push('username must be 3-24 alphanumeric or underscore characters');
  }
  if (!EMAIL_RE.test(email)) {
    errors.push('email must be a valid email address');
  }
  if (password.length < 6) {
    errors.push('password must be at least 6 characters');
  }

  return errors.length
    ? { ok: false, errors }
    : { ok: true, data: { username, email, password, country: country || 'US' } };
}

export function validateLoginBody(body) {
  const identifier = String(body?.identifier || body?.email || body?.username || '').trim();
  const password = typeof body?.password === 'string' ? body.password : '';
  if (!identifier || !password) {
    return { ok: false, errors: ['identifier and password are required'] };
  }
  return { ok: true, data: { identifier: identifier.toLowerCase(), password } };
}

export function validateMovePayload(payload) {
  const errors = [];
  const gameId = typeof payload?.gameId === 'string' ? payload.gameId.trim() : '';
  const from = typeof payload?.from === 'string' ? payload.from.trim().toLowerCase() : '';
  const to = typeof payload?.to === 'string' ? payload.to.trim().toLowerCase() : '';
  const promotion = payload?.promotion ? String(payload.promotion).trim().toLowerCase() : undefined;
  const expectedVersion =
    payload?.expectedVersion !== undefined ? Number(payload.expectedVersion) : undefined;

  if (!gameId) errors.push('gameId is required');
  if (!/^[a-h][1-8]$/.test(from)) errors.push('from must be a valid square (e.g. e2)');
  if (!/^[a-h][1-8]$/.test(to)) errors.push('to must be a valid square (e.g. e4)');
  if (promotion && !['q', 'r', 'b', 'n'].includes(promotion)) {
    errors.push('promotion must be q, r, b, or n');
  }
  if (expectedVersion !== undefined && (!Number.isInteger(expectedVersion) || expectedVersion < 0)) {
    errors.push('expectedVersion must be a non-negative integer');
  }

  return errors.length
    ? { ok: false, errors }
    : { ok: true, data: { gameId, from, to, promotion, expectedVersion } };
}

export function validateOnboardingBody(body) {
  const allowedLevels = ['beginner', 'casual', 'intermediate', 'advanced', 'expert'];
  const experienceLevel = allowedLevels.includes(body?.experienceLevel)
    ? body.experienceLevel
    : 'beginner';
  const goals = Array.isArray(body?.goals)
    ? body.goals.map((g) => String(g).trim()).filter(Boolean).slice(0, 6)
    : [];
  const preferredTimeControl = typeof body?.preferredTimeControl === 'string'
    ? body.preferredTimeControl.trim()
    : '10+0';
  const country = typeof body?.country === 'string'
    ? body.country.trim().toUpperCase().slice(0, 4)
    : undefined;
  const preferredLanguage = typeof body?.preferredLanguage === 'string'
    ? body.preferredLanguage.trim().slice(0, 10)
    : undefined;
  const bio = typeof body?.bio === 'string' ? body.bio.trim().slice(0, 280) : undefined;
  const avatar = typeof body?.avatar === 'string' ? body.avatar.trim().slice(0, 16) : undefined;

  return {
    ok: true,
    data: {
      experienceLevel,
      goals,
      preferredTimeControl,
      country,
      preferredLanguage,
      bio,
      avatar,
    },
  };
}

export function validateProfilePatchBody(body) {
  const data = {};
  if (typeof body?.bio === 'string') data.bio = body.bio.trim().slice(0, 280);
  if (typeof body?.avatar === 'string' && body.avatar.trim()) data.avatar = body.avatar.trim().slice(0, 16);
  if (typeof body?.country === 'string' && body.country.trim()) {
    data.country = body.country.trim().toUpperCase().slice(0, 4);
  }
  if (typeof body?.preferredLanguage === 'string' && body.preferredLanguage.trim()) {
    data.preferredLanguage = body.preferredLanguage.trim().slice(0, 10);
  }
  if (body?.preferences && typeof body.preferences === 'object') {
    data.preferences = body.preferences;
  }
  return { ok: true, data };
}

export function validateSavedAnalysisBody(body) {
  const errors = [];
  const title = typeof body?.title === 'string' ? body.title.trim().slice(0, 120) : '';
  const fen = typeof body?.fen === 'string' ? body.fen.trim() : '';
  const pgn = typeof body?.pgn === 'string' ? body.pgn.trim() : '';
  const notes = typeof body?.notes === 'string' ? body.notes.trim().slice(0, 2000) : '';
  const variations = Array.isArray(body?.variations) ? body.variations.slice(0, 50) : [];

  if (!title) errors.push('title is required');
  if (!fen) errors.push('fen is required');

  return errors.length
    ? { ok: false, errors }
    : { ok: true, data: { title, fen, pgn, notes, variations } };
}

export function validateBody(validator) {
  return (req, res, next) => {
    const result = validator(req.body || {});
    if (!result.ok) {
      return res.status(400).json({ error: result.errors.join('; '), errors: result.errors });
    }
    req.validatedBody = result.data;
    return next();
  };
}
