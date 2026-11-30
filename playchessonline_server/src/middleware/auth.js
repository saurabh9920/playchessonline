import jwt from 'jsonwebtoken';
import { CONFIG } from '../config.js';
import { db } from '../store/db.js';

export const STAFF_ROLES = Object.freeze([
  'super_admin',
  'admin',
  'moderator',
  'content_manager',
  'tournament_organizer',
  'coach',
  'club_admin',
]);

export function signToken(user) {
  return jwt.sign({ id: user.id, username: user.username, role: user.role }, CONFIG.JWT_SECRET, {
    expiresIn: '15m',
  });
}

export function signRefreshToken(user, sessionId) {
  return jwt.sign(
    { id: user.id, sessionId, type: 'refresh' },
    CONFIG.REFRESH_SECRET,
    { expiresIn: '30d' },
  );
}

export function verifyRefreshToken(token) {
  return jwt.verify(token, CONFIG.REFRESH_SECRET);
}

export function optionalAuth(req, _res, next) {
  const header = req.headers.authorization;
  if (header?.startsWith('Bearer ')) {
    const token = header.slice(7);
    try {
      const payload = jwt.verify(token, CONFIG.JWT_SECRET);
      const user = db.data.users.find((u) => u.id === payload.id && !u.deletedAt);
      if (user && !user.banned) {
        req.user = user;
      }
    } catch {
      // ignore invalid token in optionalAuth
    }
  }
  next();
}

export function requireAuth(req, res, next) {
  const header = req.headers.authorization;
  if (!header?.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Authentication required' });
  }
  const token = header.slice(7);
  try {
    const payload = jwt.verify(token, CONFIG.JWT_SECRET);
    const user = db.data.users.find((u) => u.id === payload.id && !u.deletedAt);
    if (!user) return res.status(401).json({ error: 'User not found' });
    if (user.banned) return res.status(403).json({ error: 'Account is suspended' });
    req.user = user;
    next();
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }
}

export function requireRole(...roles) {
  return (req, res, next) => {
    requireAuth(req, res, () => {
      if (req.user.role === 'super_admin' || roles.includes(req.user.role)) {
        return next();
      }
      return res.status(403).json({ error: `Required role: ${roles.join(' or ')}` });
    });
  };
}

export function requireAdmin(req, res, next) {
  return requireRole('admin', 'super_admin')(req, res, next);
}

export function requireModerator(req, res, next) {
  return requireRole('admin', 'super_admin', 'moderator')(req, res, next);
}
