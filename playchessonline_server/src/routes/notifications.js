import { Router } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { requireAuth } from '../middleware/auth.js';
import { db } from '../store/db.js';

const router = Router();

export async function createNotification({ userId, notificationType, title, payload = {} }) {
  const entry = {
    id: `notif-${uuidv4().slice(0, 8)}`,
    userId,
    notificationType,
    title,
    payload,
    readAt: null,
    createdAt: new Date().toISOString(),
  };

  await db.query(
    `INSERT INTO notifications (id, user_id, notification_type, title, payload, created_at)
     VALUES ($1,$2,$3,$4,$5::jsonb,$6)`,
    [entry.id, entry.userId, entry.notificationType, entry.title, JSON.stringify(entry.payload), entry.createdAt],
  );
  return entry;
}

router.get('/', requireAuth, async (req, res) => {
  const r = await db.query(
    'SELECT * FROM notifications WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50',
    [req.user.id],
  );
  res.json({
    notifications: r.rows,
    unreadCount: r.rows.filter((n) => !n.read_at).length,
  });
});

router.post('/:id/read', requireAuth, async (req, res) => {
  await db.query(
    'UPDATE notifications SET read_at = NOW() WHERE id = $1 AND user_id = $2',
    [req.params.id, req.user.id],
  );
  res.json({ ok: true });
});

router.post('/read-all', requireAuth, async (req, res) => {
  await db.query(
    'UPDATE notifications SET read_at = NOW() WHERE user_id = $1 AND read_at IS NULL',
    [req.user.id],
  );
  res.json({ ok: true });
});

export default router;
