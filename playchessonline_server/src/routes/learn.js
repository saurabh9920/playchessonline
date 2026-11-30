import { Router } from 'express';
import { Chess } from 'chess.js';
import { v4 as uuidv4 } from 'uuid';
import { optionalAuth, requireAuth, requireRole } from '../middleware/auth.js';
import { db } from '../store/db.js';

const router = Router();

function mapCourseRow(row) {
  return {
    id: row.id,
    title: row.title,
    description: row.description,
    category: row.category,
    difficulty: row.difficulty,
    instructor: row.instructor,
    estimatedMinutes: row.estimated_minutes,
    isPublished: Boolean(row.is_published),
    lessons: row.lessons || [],
  };
}

router.get('/courses', optionalAuth, async (req, res) => {
  const { category, difficulty } = req.query;
  const conditions = ['is_published = TRUE'];
  const params = [];

  if (category) {
    params.push(category);
    conditions.push(`category = $${params.length}`);
  }
  if (difficulty) {
    params.push(difficulty);
    conditions.push(`difficulty = $${params.length}`);
  }

  const r = await db.query(
    `SELECT * FROM courses WHERE ${conditions.join(' AND ')} ORDER BY created_at ASC`,
    params,
  );
  res.json({ courses: r.rows.map(mapCourseRow) });
});

router.get('/courses/:id', async (req, res) => {
  const r = await db.query('SELECT * FROM courses WHERE id = $1', [req.params.id]);
  if (!r.rows[0]) return res.status(404).json({ error: 'Course not found' });
  res.json({ course: mapCourseRow(r.rows[0]) });
});

router.post('/courses', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
  const {
    title,
    description = '',
    category = 'tactics',
    difficulty = 'beginner',
    instructor = 'PlayChessOnline Coach',
    estimatedMinutes = 20,
    lessons = [],
  } = req.body || {};
  if (!title) return res.status(400).json({ error: 'title is required' });

  const course = {
    id: `course-${uuidv4().slice(0, 8)}`,
    title,
    description,
    category,
    difficulty,
    instructor,
    estimatedMinutes: Number(estimatedMinutes) || 20,
    isPublished: true,
    lessons: Array.isArray(lessons) ? lessons : [],
  };

  await db.query(
    `INSERT INTO courses (id, title, description, category, difficulty, instructor, estimated_minutes, is_published, lessons)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9::jsonb)`,
    [
      course.id,
      course.title,
      course.description,
      course.category,
      course.difficulty,
      course.instructor,
      course.estimatedMinutes,
      course.isPublished,
      JSON.stringify(course.lessons),
    ],
  );

  res.status(201).json({ course });
});

router.post('/courses/:id/lessons', requireRole('admin', 'super_admin', 'content_manager'), async (req, res) => {
  const { title, fen, prompt = '', solutionUci, lessonType = 'interactive' } = req.body || {};
  if (!title || !fen || !solutionUci) {
    return res.status(400).json({ error: 'title, fen, and solutionUci are required' });
  }
  try {
    new Chess(fen);
  } catch (err) {
    return res.status(400).json({ error: `Invalid FEN: ${err.message}` });
  }

  const r = await db.query('SELECT * FROM courses WHERE id = $1', [req.params.id]);
  if (!r.rows[0]) return res.status(404).json({ error: 'Course not found' });
  const course = mapCourseRow(r.rows[0]);

  const lesson = {
    id: `lesson-${uuidv4().slice(0, 8)}`,
    title,
    sequenceNumber: course.lessons.length + 1,
    lessonType,
    fen,
    prompt,
    solutionUci,
  };
  course.lessons.push(lesson);

  await db.query('UPDATE courses SET lessons = $1::jsonb WHERE id = $2', [
    JSON.stringify(course.lessons),
    course.id,
  ]);
  res.status(201).json({ lesson, course });
});

router.post('/lessons/:lessonId/verify', async (req, res) => {
  const { move } = req.body || {};
  if (!move) return res.status(400).json({ error: 'move is required' });

  const r = await db.query('SELECT lessons FROM courses');
  let targetLesson = null;
  for (const row of r.rows) {
    const found = (row.lessons || []).find((l) => l.id === req.params.lessonId);
    if (found) {
      targetLesson = found;
      break;
    }
  }
  if (!targetLesson) return res.status(404).json({ error: 'Lesson not found' });

  const chess = new Chess(targetLesson.fen);
  const token = String(move).trim();
  let moveObj = null;
  if (/^[a-h][1-8][a-h][1-8][qrbn]?$/i.test(token)) {
    moveObj = chess.move({ from: token.slice(0, 2), to: token.slice(2, 4), promotion: token[4] });
  } else {
    try {
      moveObj = chess.move(token);
    } catch {
      moveObj = null;
    }
  }
  if (!moveObj) return res.status(400).json({ correct: false, error: 'Illegal move' });

  const playedUci = `${moveObj.from}${moveObj.to}${moveObj.promotion || ''}`;
  const correct = playedUci === targetLesson.solutionUci;
  res.json({
    correct,
    playedUci,
    playedSan: moveObj.san,
    expectedUci: targetLesson.solutionUci,
    fenAfter: chess.fen(),
  });
});

router.post('/lessons/:lessonId/complete', requireAuth, async (req, res) => {
  const { score = 100 } = req.body || {};
  const entry = {
    userId: req.user.id,
    lessonId: req.params.lessonId,
    score: Number(score) || 100,
    status: 'completed',
    completedAt: new Date().toISOString(),
  };

  await db.query(
    `INSERT INTO lesson_progress (id, user_id, lesson_id, score, status, completed_at)
     VALUES ($1,$2,$3,$4,$5,$6)
     ON CONFLICT (user_id, lesson_id) DO UPDATE SET score = EXCLUDED.score, completed_at = EXCLUDED.completed_at`,
    [`lp-${uuidv4().slice(0, 8)}`, entry.userId, entry.lessonId, entry.score, entry.status, entry.completedAt],
  );
  res.json({ progress: entry });
});

router.get('/progress', requireAuth, async (req, res) => {
  const r = await db.query(
    'SELECT lesson_id, score, status, completed_at FROM lesson_progress WHERE user_id = $1 ORDER BY completed_at DESC',
    [req.user.id],
  );
  res.json({ progress: r.rows });
});

router.get('/practice', async (req, res) => {
  const { category } = req.query;
  const r = category
    ? await db.query('SELECT * FROM practice_drills WHERE category = $1 ORDER BY created_at ASC', [category])
    : await db.query('SELECT * FROM practice_drills ORDER BY created_at ASC');
  res.json({ drills: r.rows });
});

export default router;
