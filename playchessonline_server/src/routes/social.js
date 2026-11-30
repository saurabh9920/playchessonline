import { Router } from 'express';
import { v4 as uuidv4 } from 'uuid';
import { requireAuth, optionalAuth } from '../middleware/auth.js';
import { db } from '../store/db.js';
import { createNotification } from './notifications.js';

const router = Router();

function mapClubRow(row) {
  return {
    id: row.id,
    name: row.name,
    description: row.description,
    visibility: row.visibility,
    ownerId: row.owner_id,
    members: row.members || [],
    createdAt: row.created_at,
  };
}

// --- Friends ---
router.get('/friends', requireAuth, async (req, res) => {
  const r = await db.query(
    'SELECT * FROM friendships WHERE requester_id = $1 OR receiver_id = $1 ORDER BY created_at DESC',
    [req.user.id],
  );
  res.json({ friendships: r.rows });
});

router.post('/friends/request', requireAuth, async (req, res) => {
  const { receiverId } = req.body || {};
  if (!receiverId || receiverId === req.user.id) {
    return res.status(400).json({ error: 'Valid receiverId is required' });
  }

  const dup = await db.query(
    `SELECT id FROM friendships
     WHERE (requester_id = $1 AND receiver_id = $2) OR (requester_id = $2 AND receiver_id = $1)`,
    [req.user.id, receiverId],
  );
  if (dup.rows.length > 0) {
    return res.status(409).json({ error: 'Friendship already exists' });
  }

  const friendship = {
    id: `fr-${uuidv4().slice(0, 8)}`,
    requesterId: req.user.id,
    receiverId,
    status: 'pending',
    createdAt: new Date().toISOString(),
  };

  await db.query(
    `INSERT INTO friendships (id, requester_id, receiver_id, status, created_at)
     VALUES ($1,$2,$3,$4,$5)`,
    [friendship.id, friendship.requesterId, friendship.receiverId, friendship.status, friendship.createdAt],
  );

  await createNotification({
    userId: receiverId,
    notificationType: 'friend_request',
    title: `${req.user.username} sent you a friend request`,
    payload: { friendshipId: friendship.id, fromUserId: req.user.id },
  });

  res.status(201).json({ friendship });
});

router.post('/friends/:id/accept', requireAuth, async (req, res) => {
  const r = await db.query(
    `UPDATE friendships SET status = 'accepted' WHERE id = $1 AND receiver_id = $2 RETURNING *`,
    [req.params.id, req.user.id],
  );
  if (!r.rows[0]) return res.status(404).json({ error: 'Friend request not found' });
  res.json({ friendship: r.rows[0] });
});

router.post('/friends/:id/decline', requireAuth, async (req, res) => {
  const r = await db.query(
    `UPDATE friendships SET status = 'declined' WHERE id = $1 AND receiver_id = $2 RETURNING *`,
    [req.params.id, req.user.id],
  );
  if (!r.rows[0]) return res.status(404).json({ error: 'Friend request not found' });
  res.json({ friendship: r.rows[0] });
});

router.delete('/friends/:id', requireAuth, async (req, res) => {
  await db.query(
    'DELETE FROM friendships WHERE id = $1 AND (requester_id = $2 OR receiver_id = $2)',
    [req.params.id, req.user.id],
  );
  res.json({ ok: true });
});

// --- Clubs & Discussions ---
router.get('/clubs', optionalAuth, async (_req, res) => {
  const r = await db.query('SELECT * FROM clubs ORDER BY created_at ASC');
  res.json({ clubs: r.rows.map(mapClubRow) });
});

router.get('/clubs/:id', optionalAuth, async (req, res) => {
  const cRes = await db.query('SELECT * FROM clubs WHERE id = $1', [req.params.id]);
  if (!cRes.rows[0]) return res.status(404).json({ error: 'Club not found' });
  const club = mapClubRow(cRes.rows[0]);

  const dRes = await db.query(
    'SELECT * FROM club_discussions WHERE club_id = $1 ORDER BY created_at DESC LIMIT 50',
    [club.id],
  );
  res.json({ club, discussions: dRes.rows });
});

router.post('/clubs', requireAuth, async (req, res) => {
  const { name, description = '', visibility = 'public' } = req.body || {};
  if (!name) return res.status(400).json({ error: 'name is required' });
  const club = {
    id: `club-${uuidv4().slice(0, 8)}`,
    name: String(name).trim().slice(0, 80),
    description: String(description).trim().slice(0, 400),
    visibility: ['public', 'private'].includes(visibility) ? visibility : 'public',
    ownerId: req.user.id,
    members: [req.user.id],
  };

  await db.query(
    `INSERT INTO clubs (id, name, description, visibility, owner_id, members)
     VALUES ($1,$2,$3,$4,$5,$6::jsonb)`,
    [club.id, club.name, club.description, club.visibility, club.ownerId, JSON.stringify(club.members)],
  );
  res.status(201).json({ club });
});

router.post('/clubs/:id/join', requireAuth, async (req, res) => {
  const r = await db.query('SELECT * FROM clubs WHERE id = $1', [req.params.id]);
  if (!r.rows[0]) return res.status(404).json({ error: 'Club not found' });
  const club = mapClubRow(r.rows[0]);
  if (!club.members.includes(req.user.id)) {
    club.members.push(req.user.id);
    await db.query('UPDATE clubs SET members = $1::jsonb WHERE id = $2', [
      JSON.stringify(club.members),
      club.id,
    ]);
  }
  res.json({ club });
});

router.post('/clubs/:id/leave', requireAuth, async (req, res) => {
  const r = await db.query('SELECT * FROM clubs WHERE id = $1', [req.params.id]);
  if (!r.rows[0]) return res.status(404).json({ error: 'Club not found' });
  const club = mapClubRow(r.rows[0]);
  club.members = club.members.filter((m) => m !== req.user.id);
  await db.query('UPDATE clubs SET members = $1::jsonb WHERE id = $2', [
    JSON.stringify(club.members),
    club.id,
  ]);
  res.json({ club });
});

router.get('/clubs/:id/discussions', async (req, res) => {
  const r = await db.query(
    'SELECT * FROM club_discussions WHERE club_id = $1 ORDER BY created_at DESC LIMIT 50',
    [req.params.id],
  );
  res.json({ discussions: r.rows });
});

router.post('/clubs/:id/discussions', requireAuth, async (req, res) => {
  const { content } = req.body || {};
  if (!content?.trim()) return res.status(400).json({ error: 'content is required' });
  const post = {
    id: `post-${uuidv4().slice(0, 8)}`,
    clubId: req.params.id,
    authorId: req.user.id,
    authorUsername: req.user.username,
    content: content.trim().slice(0, 1000),
    createdAt: new Date().toISOString(),
  };
  await db.query(
    `INSERT INTO club_discussions (id, club_id, author_id, author_username, content, created_at)
     VALUES ($1,$2,$3,$4,$5,$6)`,
    [post.id, post.clubId, post.authorId, post.authorUsername, post.content, post.createdAt],
  );
  res.status(201).json({ discussion: post });
});

// --- Direct Messaging ---
router.get('/messages/conversations', requireAuth, async (req, res) => {
  const r = await db.query(
    `SELECT DISTINCT ON (peer_id)
       CASE WHEN sender_id = $1 THEN receiver_id ELSE sender_id END AS peer_id,
       content, created_at, read_at
     FROM messages
     WHERE sender_id = $1 OR receiver_id = $1
     ORDER BY peer_id, created_at DESC`,
    [req.user.id],
  );
  res.json({ conversations: r.rows });
});

router.get('/messages/:peerId', requireAuth, async (req, res) => {
  const r = await db.query(
    `SELECT * FROM messages
     WHERE (sender_id = $1 AND receiver_id = $2) OR (sender_id = $2 AND receiver_id = $1)
     ORDER BY created_at ASC LIMIT 100`,
    [req.user.id, req.params.peerId],
  );
  await db.query(
    'UPDATE messages SET read_at = NOW() WHERE sender_id = $1 AND receiver_id = $2 AND read_at IS NULL',
    [req.params.peerId, req.user.id],
  );
  res.json({ messages: r.rows });
});

router.post('/messages', requireAuth, async (req, res) => {
  const { receiverId, content } = req.body || {};
  if (!receiverId || !content?.trim()) {
    return res.status(400).json({ error: 'receiverId and content are required' });
  }
  const msg = {
    id: `msg-${uuidv4().slice(0, 8)}`,
    senderId: req.user.id,
    receiverId,
    content: content.trim().slice(0, 1000),
    readAt: null,
    createdAt: new Date().toISOString(),
  };
  await db.query(
    `INSERT INTO messages (id, sender_id, receiver_id, content, created_at)
     VALUES ($1,$2,$3,$4,$5)`,
    [msg.id, msg.senderId, msg.receiverId, msg.content, msg.createdAt],
  );
  res.status(201).json({ message: msg });
});

export default router;
