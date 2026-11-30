import { Router } from 'express';
import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import { v4 as uuidv4 } from 'uuid';
import { CONFIG } from '../config.js';
import { db } from '../store/db.js';
import { requireAuth, signRefreshToken, signToken, verifyRefreshToken } from '../middleware/auth.js';
import { validateBody, validateLoginBody, validateRegisterBody } from '../validation/schemas.js';
import { verifyFirebaseIdToken } from '../services/firebaseAuthService.js';

const router = Router();

function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function buildDefaultUser({ id, username, email, passwordHash = '', role = 'player', country = 'US', emailVerified = false }) {
  return {
    id,
    username,
    email,
    passwordHash,
    role,
    country,
    avatar: '♟️',
    bio: role === 'guest' ? 'Guest player' : 'New PlayChessOnline player',
    preferredLanguage: 'en',
    experienceLevel: 'beginner',
    preferences: { boardTheme: 'green', pieceTheme: 'classic', soundEnabled: true },
    ratings: {
      bullet: role === 'guest' ? 1000 : CONFIG.DEFAULT_ELO,
      blitz: role === 'guest' ? 1000 : CONFIG.DEFAULT_ELO,
      rapid: role === 'guest' ? 1000 : CONFIG.DEFAULT_ELO,
      classical: role === 'guest' ? 1000 : CONFIG.DEFAULT_ELO,
      puzzle: role === 'guest' ? 1000 : CONFIG.DEFAULT_ELO,
    },
    glicko2: {},
    stats: { wins: 0, losses: 0, draws: 0, puzzlesSolved: 0 },
    onboarding: {},
    twoFactorEnabled: false,
    emailVerified,
    banned: false,
    createdAt: new Date().toISOString(),
  };
}

async function issueSessionTokens(user, req = null) {
  const sessionId = `sess-${uuidv4().slice(0, 12)}`;
  const token = signToken(user);
  const refreshToken = signRefreshToken(user, sessionId);
  const refreshTokenHash = hashToken(refreshToken);
  const expiresAt = new Date(Date.now() + 30 * 86_400_000).toISOString();
  const deviceInfo = {
    userAgent: req?.headers?.['user-agent'] || 'unknown',
    ip: req?.ip || 'unknown',
  };

  await db.query(
    `INSERT INTO user_sessions (id, user_id, refresh_token_hash, device_info, expires_at)
     VALUES ($1,$2,$3,$4::jsonb,$5)`,
    [sessionId, user.id, refreshTokenHash, JSON.stringify(deviceInfo), expiresAt],
  );

  return { token, refreshToken, sessionId };
}

async function linkOrCreateOAuthUser({ provider, providerUserId, email, username, emailVerified = true, avatar }) {
  const normalizedEmail = email ? String(email).trim().toLowerCase() : null;
  let user = null;

  const linked = await db.query(
    'SELECT user_id FROM auth_accounts WHERE provider = $1 AND provider_user_id = $2',
    [provider, String(providerUserId)],
  );
  if (linked.rows[0]) {
    user = db.data.users.find((u) => u.id === linked.rows[0].user_id && !u.deletedAt);
  }

  if (!user && normalizedEmail) {
    user = db.data.users.find((u) => !u.deletedAt && u.email.toLowerCase() === normalizedEmail);
  }

  if (!user) {
    if (db.data.platformConfig?.allowRegistration === false) {
      const err = new Error('Registration is currently disabled by administrator');
      err.status = 403;
      throw err;
    }

    const baseName =
      String(username || (normalizedEmail ? normalizedEmail.split('@')[0] : 'player'))
        .replace(/[^a-zA-Z0-9_]/g, '_')
        .slice(0, 18) || 'player';
    const uniqueName = db.data.users.some((u) => u.username.toLowerCase() === baseName.toLowerCase())
      ? `${baseName}_${Math.floor(100 + Math.random() * 900)}`
      : baseName;

    user = buildDefaultUser({
      id: `user-${uuidv4().slice(0, 8)}`,
      username: uniqueName,
      email: normalizedEmail || `${provider}_${providerUserId}@firebase.playchessonline.local`,
      emailVerified: Boolean(emailVerified),
    });
    if (avatar) user.avatar = String(avatar).slice(0, 200);
    db.data.users.push(user);
    await db.save();
  } else if (emailVerified && !user.emailVerified) {
    user.emailVerified = true;
    await db.save();
  }

  if (user.banned) {
    const err = new Error('Account has been suspended');
    err.status = 403;
    throw err;
  }

  await db.query(
    `INSERT INTO auth_accounts (id, user_id, provider, provider_user_id)
     VALUES ($1,$2,$3,$4) ON CONFLICT (provider, provider_user_id) DO NOTHING`,
    [`oa-${uuidv4().slice(0, 8)}`, user.id, provider, String(providerUserId)],
  );

  return user;
}

async function handleFirebaseSignIn(req, res, { requireGoogleProvider = false } = {}) {
  const { idToken } = req.body || {};
  if (!idToken) {
    return res.status(400).json({ error: 'Firebase idToken is required' });
  }

  const verifier = req.app?.locals?.verifyFirebaseIdToken || verifyFirebaseIdToken;

  let claims;
  try {
    claims = await verifier(String(idToken));
  } catch (err) {
    return res.status(401).json({ error: `Invalid Firebase ID token: ${err.message}` });
  }

  if (requireGoogleProvider && claims.signInProvider !== 'google.com') {
    return res.status(403).json({
      error: `Expected Google Sign-In via Firebase (google.com), got ${claims.signInProvider}`,
    });
  }

  try {
    const provider = claims.signInProvider === 'google.com' ? 'firebase-google' : `firebase-${claims.signInProvider}`;
    const user = await linkOrCreateOAuthUser({
      provider,
      providerUserId: claims.uid,
      email: claims.email,
      username: claims.name,
      emailVerified: claims.emailVerified,
    });

    const { token, refreshToken } = await issueSessionTokens(user, req);
    return res.json({
      token,
      refreshToken,
      user: db.sanitizeUser(user),
      firebase: {
        uid: claims.uid,
        provider: claims.signInProvider,
        emailVerified: claims.emailVerified,
      },
    });
  } catch (err) {
    return res.status(err.status || 400).json({ error: err.message });
  }
}

router.get('/providers', (_req, res) => {
  res.json({
    emailPassword: true,
    guest: db.data.platformConfig?.allowGuestPlay !== false,
    registration: db.data.platformConfig?.allowRegistration !== false,
    google: {
      via: 'firebase',
      configured: Boolean(CONFIG.FIREBASE_PROJECT_ID),
      projectId: CONFIG.FIREBASE_PROJECT_ID || null,
      endpoint: '/api/auth/google',
    },
    firebase: {
      configured: Boolean(CONFIG.FIREBASE_PROJECT_ID),
      projectId: CONFIG.FIREBASE_PROJECT_ID || null,
      endpoint: '/api/auth/firebase',
    },
  });
});

router.post('/register', validateBody(validateRegisterBody), async (req, res) => {
  if (db.data.platformConfig?.allowRegistration === false) {
    return res.status(403).json({ error: 'Registration is currently disabled by administrator' });
  }

  const { username, email, password, country } = req.validatedBody;
  const exists = db.data.users.find(
    (u) => !u.deletedAt && (u.email.toLowerCase() === email || u.username.toLowerCase() === username.toLowerCase()),
  );
  if (exists) {
    return res.status(409).json({ error: 'Username or email already exists' });
  }

  const newUser = buildDefaultUser({
    id: `user-${uuidv4().slice(0, 8)}`,
    username,
    email,
    passwordHash: bcrypt.hashSync(password, 10),
    role: 'player',
    country,
  });

  db.data.users.push(newUser);
  await db.save();

  const { token, refreshToken } = await issueSessionTokens(newUser, req);
  res.status(201).json({ token, refreshToken, user: db.sanitizeUser(newUser) });
});

router.post('/login', validateBody(validateLoginBody), async (req, res) => {
  const { identifier: loginKey, password } = req.validatedBody;

  let user = db.data.users.find(
    (u) => !u.deletedAt && (u.email.toLowerCase() === loginKey || u.username.toLowerCase() === loginKey),
  );
  if (!user) {
    await db.reload();
    user = db.data.users.find(
      (u) => !u.deletedAt && (u.email.toLowerCase() === loginKey || u.username.toLowerCase() === loginKey),
    );
  }
  if (!user || !bcrypt.compareSync(password, user.passwordHash)) {
    return res.status(401).json({ error: 'Invalid credentials' });
  }
  if (user.banned) {
    return res.status(403).json({ error: 'Account has been suspended' });
  }

  const { token, refreshToken } = await issueSessionTokens(user, req);
  res.json({ token, refreshToken, user: db.sanitizeUser(user) });
});

router.post('/guest', async (req, res) => {
  if (db.data.platformConfig?.allowGuestPlay === false) {
    return res.status(403).json({ error: 'Guest play is currently disabled' });
  }

  const suffix = Math.floor(1000 + Math.random() * 9000);
  const guestUser = buildDefaultUser({
    id: `guest-${uuidv4().slice(0, 8)}`,
    username: `Guest_${suffix}`,
    email: `guest_${suffix}_${uuidv4().slice(0, 4)}@playchessonline.local`,
    role: 'guest',
    country: 'UN',
  });

  db.data.users.push(guestUser);
  await db.save();

  const { token, refreshToken } = await issueSessionTokens(guestUser, req);
  res.status(201).json({ token, refreshToken, user: db.sanitizeUser(guestUser) });
});

router.post('/google', (req, res) => handleFirebaseSignIn(req, res, { requireGoogleProvider: true }));
router.post('/firebase', (req, res) => handleFirebaseSignIn(req, res, { requireGoogleProvider: false }));

router.post('/oauth', async (req, res) => {
  const { provider, idToken, providerUserId, email, username } = req.body || {};

  if (idToken || provider === 'google') {
    return handleFirebaseSignIn(req, res, { requireGoogleProvider: provider === 'google' });
  }

  if (provider !== 'apple' || !providerUserId || !email) {
    return res.status(400).json({
      error: 'Use Firebase idToken for Google login, or provide provider (apple), providerUserId, and email',
    });
  }

  try {
    const user = await linkOrCreateOAuthUser({ provider, providerUserId, email, username });
    const { token, refreshToken } = await issueSessionTokens(user, req);
    return res.json({ token, refreshToken, user: db.sanitizeUser(user) });
  } catch (err) {
    return res.status(err.status || 400).json({ error: err.message });
  }
});

router.post('/refresh', async (req, res) => {
  const { refreshToken } = req.body || {};
  if (!refreshToken) return res.status(400).json({ error: 'refreshToken is required' });

  try {
    const payload = verifyRefreshToken(refreshToken);
    if (payload.type !== 'refresh') {
      return res.status(401).json({ error: 'Invalid refresh token' });
    }
    const tokenHash = hashToken(refreshToken);
    const resDb = await db.query('SELECT * FROM user_sessions WHERE id = $1', [payload.sessionId]);
    const row = resDb.rows[0];

    if (!row || row.revoked_at || row.refresh_token_hash !== tokenHash || new Date(row.expires_at) < new Date()) {
      return res.status(401).json({ error: 'Refresh token revoked or expired' });
    }

    const user = db.data.users.find((u) => !u.deletedAt && (u.id === payload.userId || u.id === payload.id));
    if (!user || user.banned) {
      return res.status(401).json({ error: 'User not found or suspended' });
    }

    await db.query('UPDATE user_sessions SET revoked_at = NOW() WHERE id = $1', [row.id]);
    const rotated = await issueSessionTokens(user, req);
    return res.json({ token: rotated.token, refreshToken: rotated.refreshToken, user: db.sanitizeUser(user) });
  } catch {
    return res.status(401).json({ error: 'Invalid or expired refresh token' });
  }
});

router.post('/logout', async (req, res) => {
  const { refreshToken } = req.body || {};
  if (refreshToken) {
    try {
      const payload = verifyRefreshToken(refreshToken);
      await db.query('UPDATE user_sessions SET revoked_at = NOW() WHERE id = $1', [payload.sessionId]);
    } catch {
      // ignore invalid token on logout
    }
  }
  res.json({ ok: true });
});

router.post('/verify-email/request', requireAuth, async (req, res) => {
  const rawToken = crypto.randomBytes(24).toString('hex');
  const tokenHash = hashToken(rawToken);
  const expiresAt = new Date(Date.now() + 24 * 3_600_000).toISOString();
  await db.query(
    `INSERT INTO auth_tokens (id, user_id, token_type, token_hash, expires_at) VALUES ($1,$2,'email_verify',$3,$4)`,
    [`tok-${uuidv4().slice(0, 8)}`, req.user.id, tokenHash, expiresAt],
  );
  res.json({
    ok: true,
    message: 'Verification token generated',
    ...(CONFIG.NODE_ENV !== 'production' ? { verificationToken: rawToken } : {}),
  });
});

router.post('/verify-email/confirm', async (req, res) => {
  const { token } = req.body || {};
  if (!token) return res.status(400).json({ error: 'token is required' });

  const tokenHash = hashToken(String(token));
  const r = await db.query(
    `SELECT * FROM auth_tokens WHERE token_hash = $1 AND token_type = 'email_verify'`,
    [tokenHash],
  );
  const entry = r.rows[0];

  if (!entry || entry.used_at || new Date(entry.expires_at) < new Date()) {
    return res.status(400).json({ error: 'Invalid or expired verification token' });
  }

  const user = db.data.users.find((u) => u.id === entry.user_id);
  if (user) {
    user.emailVerified = true;
    await db.save();
  }
  await db.query('UPDATE auth_tokens SET used_at = NOW() WHERE id = $1', [entry.id]);

  res.json({ ok: true, emailVerified: true });
});

router.post('/password-reset/request', async (req, res) => {
  const email = String(req.body?.email || '').trim().toLowerCase();
  if (!email) return res.status(400).json({ error: 'email is required' });

  const user = db.data.users.find((u) => !u.deletedAt && u.email.toLowerCase() === email);
  if (!user) {
    return res.json({ ok: true, message: 'If an account exists, a password reset token was generated' });
  }

  const rawToken = crypto.randomBytes(24).toString('hex');
  const tokenHash = hashToken(rawToken);
  const expiresAt = new Date(Date.now() + 3_600_000).toISOString();
  await db.query(
    `INSERT INTO auth_tokens (id, user_id, token_type, token_hash, expires_at) VALUES ($1,$2,'password_reset',$3,$4)`,
    [`tok-${uuidv4().slice(0, 8)}`, user.id, tokenHash, expiresAt],
  );

  res.json({
    ok: true,
    message: 'If an account exists, a password reset token was generated',
    ...(CONFIG.NODE_ENV !== 'production' ? { resetToken: rawToken } : {}),
  });
});

router.post('/password-reset/confirm', async (req, res) => {
  const { token, newPassword } = req.body || {};
  if (!token || typeof newPassword !== 'string' || newPassword.length < 6) {
    return res.status(400).json({ error: 'Valid token and newPassword (min 6 chars) are required' });
  }

  const tokenHash = hashToken(String(token));
  const r = await db.query(
    `SELECT * FROM auth_tokens WHERE token_hash = $1 AND token_type = 'password_reset'`,
    [tokenHash],
  );
  const entry = r.rows[0];

  if (!entry || entry.used_at || new Date(entry.expires_at) < new Date()) {
    return res.status(400).json({ error: 'Invalid or expired reset token' });
  }

  const user = db.data.users.find((u) => u.id === entry.user_id);
  if (!user) return res.status(404).json({ error: 'User not found' });

  user.passwordHash = bcrypt.hashSync(newPassword, 10);
  await db.save();
  await db.query('UPDATE auth_tokens SET used_at = NOW() WHERE id = $1', [entry.id]);
  await db.query('UPDATE user_sessions SET revoked_at = NOW() WHERE user_id = $1', [user.id]);

  res.json({ ok: true });
});

router.get('/me', requireAuth, (req, res) => {
  res.json({ user: db.sanitizeUser(req.user) });
});

export default router;
