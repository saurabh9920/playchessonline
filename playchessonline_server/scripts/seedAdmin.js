import bcrypt from 'bcryptjs';
import { db } from '../src/store/db.js';

const username = process.env.ADMIN_USERNAME || 'admin';
const email = (process.env.ADMIN_EMAIL || 'admin@playchessonline.com').toLowerCase();
const password = process.env.ADMIN_PASSWORD || 'admin123';

await db.init();

const passwordHash = bcrypt.hashSync(password, 10);
const existing = db.data.users.find(
  (u) => u.username.toLowerCase() === username.toLowerCase() || u.email.toLowerCase() === email,
);

if (existing) {
  existing.role = 'admin';
  existing.passwordHash = passwordHash;
  existing.banned = false;
} else {
  db.data.users.push({
    id: 'user-admin',
    username,
    email,
    passwordHash,
    role: 'admin',
    country: 'US',
    avatar: '♚',
    bio: 'Platform Administrator',
    ratings: { bullet: 1850, blitz: 1920, rapid: 2010, classical: 1950, puzzle: 2100 },
    stats: { wins: 0, losses: 0, draws: 0, puzzlesSolved: 0 },
    banned: false,
    createdAt: new Date().toISOString(),
  });
}

await db.save();
console.log(`Admin user seeded in PostgreSQL: ${username} (${email})`);
process.exit(0);

