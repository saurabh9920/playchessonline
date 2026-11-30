import bcrypt from 'bcryptjs';
import { v4 as uuidv4 } from 'uuid';
import { CONFIG } from '../src/config.js';
import { db } from '../src/store/db.js';
import { build100Puzzles } from './seedPuzzles.js';

const SUBSCRIPTION_PLANS = [
  {
    id: 'plan-free',
    name: 'Free',
    billingInterval: 'monthly',
    priceMinor: 0,
    currency: 'USD',
    entitlements: {
      unlimitedPuzzles: true,
      dailyReviews: 1,
      puzzleRushLimit: 1,
      aiCoachQueriesPerDay: 2,
      noAds: false,
    },
  },
  {
    id: 'plan-gold',
    name: 'Gold',
    billingInterval: 'monthly',
    priceMinor: 499,
    currency: 'USD',
    entitlements: {
      unlimitedPuzzles: true,
      dailyReviews: 10,
      puzzleRushLimit: 10,
      aiCoachQueriesPerDay: 20,
      noAds: true,
    },
  },
  {
    id: 'plan-platinum',
    name: 'Platinum',
    billingInterval: 'monthly',
    priceMinor: 999,
    currency: 'USD',
    entitlements: {
      unlimitedPuzzles: true,
      dailyReviews: -1,
      puzzleRushLimit: -1,
      aiCoachQueriesPerDay: 50,
      noAds: true,
    },
  },
  {
    id: 'plan-diamond',
    name: 'Diamond',
    billingInterval: 'monthly',
    priceMinor: 1499,
    currency: 'USD',
    entitlements: {
      unlimitedPuzzles: true,
      dailyReviews: -1,
      puzzleRushLimit: -1,
      aiCoachQueriesPerDay: -1,
      noAds: true,
    },
  },
];

const INITIAL_COURSES = [
  {
    id: 'course-tactics-101',
    title: 'Mastering Tactical Forks & Pins',
    description: 'Spot double attacks, knight forks, skewers, and pins across real games.',
    category: 'tactics',
    difficulty: 'beginner',
    instructor: 'PlayChessOnline Coach',
    estimatedMinutes: 25,
    lessons: [
      {
        id: 'lesson-fork-1',
        title: 'Royal Knight Fork on f7',
        sequenceNumber: 1,
        lessonType: 'interactive',
        fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
        prompt: 'Play the aggressive tactical strike attacking f7.',
        solutionUci: 'f3g5',
        explanation: 'Ng5 hits f7 with both the knight and bishop on c4.',
      },
      {
        id: 'lesson-pin-1',
        title: 'Pinning the Queen to the King',
        sequenceNumber: 2,
        lessonType: 'interactive',
        fen: '4k3/8/8/8/4q3/8/R7/4K3 w - - 0 1',
        prompt: 'Use the e-file to pin the Black Queen against its King.',
        solutionUci: 'a2e2',
        explanation: 'Re2 pins the Black Queen to the King on e8, winning decisive material.',
      },
      {
        id: 'lesson-mate-1',
        title: 'Back Rank Checkmate Pattern',
        sequenceNumber: 3,
        lessonType: 'interactive',
        fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
        prompt: 'Deliver back-rank checkmate in one move.',
        solutionUci: 'd1d8',
        explanation: 'Rd8# exploits Black’s unmoved kingside pawns.',
      },
    ],
  },
  {
    id: 'course-endgames-101',
    title: 'Essential King & Pawn Endgames',
    description: 'Master opposition, rook cutoffs, and converting extra pawns accurately.',
    category: 'endgame',
    difficulty: 'intermediate',
    instructor: 'IM Elena Vance',
    estimatedMinutes: 30,
    lessons: [
      {
        id: 'lesson-endgame-1',
        title: 'Promoting the Passed Pawn',
        sequenceNumber: 1,
        lessonType: 'interactive',
        fen: '4k3/4P3/4K3/8/8/8/8/8 w - - 0 1',
        prompt: 'Support promotion of the passed e-pawn.',
        solutionUci: 'e6d6',
        explanation: 'Maintaining control of the promotion square ensures promotion next move.',
      },
    ],
  },
];

const INITIAL_DRILLS = [
  {
    id: 'drill-lucena',
    title: 'Lucena Bridge Position',
    category: 'endgame',
    difficulty: 'intermediate',
    fen: '1K1k4/1P6/8/8/8/8/r7/4R3 w - - 0 1',
    goal: 'Build the bridge with the rook to shelter the king.',
  },
  {
    id: 'drill-philidor',
    title: 'Philidor Rook Cutoff Defense',
    category: 'endgame',
    difficulty: 'intermediate',
    fen: '4k3/8/3PK3/8/8/8/r7/4R3 b - - 0 1',
    goal: 'Hold the draw along the 6th rank before checking from behind.',
  },
  {
    id: 'drill-kqk',
    title: 'Queen & King Basic Checkmate',
    category: 'checkmate',
    difficulty: 'beginner',
    fen: '7k/8/5KQ1/8/8/8/8/8 w - - 0 1',
    goal: 'Checkmate the lone king cleanly without stalemate.',
  },
  {
    id: 'drill-backrank',
    title: 'Back Rank Tactical Awareness',
    category: 'tactics',
    difficulty: 'beginner',
    fen: '6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1',
    goal: 'Exploit weak back-rank squares.',
  },
];

async function ensureUser({ username, email, password, role, avatar, bio, ratings }) {
  const existing = db.data.users.find((u) => u.email === email || u.username === username);
  if (existing) return existing;

  const user = {
    id: `user-${uuidv4().slice(0, 8)}`,
    username,
    email,
    passwordHash: bcrypt.hashSync(password, 10),
    role,
    country: 'US',
    avatar,
    bio,
    preferredLanguage: 'en',
    experienceLevel: 'advanced',
    preferences: { boardTheme: 'green', pieceTheme: 'classic', soundEnabled: true },
    ratings,
    glicko2: {},
    stats: { wins: 0, losses: 0, draws: 0, puzzlesSolved: 0 },
    onboarding: { completed: true, experienceLevel: 'advanced', goals: ['Platform mastery'] },
    twoFactorEnabled: false,
    banned: false,
    emailVerified: true,
    createdAt: new Date().toISOString(),
  };
  db.data.users.push(user);
  return user;
}

await db.init();

const adminPassword = process.env.ADMIN_SEED_PASSWORD || 'admin123';
const adminUser = await ensureUser({
  username: 'admin',
  email: 'admin@playchessonline.com',
  password: adminPassword,
  role: 'admin',
  avatar: '♚',
  bio: 'Platform Administrator',
  ratings: { bullet: 2000, blitz: 2050, rapid: 2100, classical: 2100, puzzle: 2150 },
});

await ensureUser({
  username: 'coach_alex',
  email: 'coach@playchessonline.com',
  password: process.env.COACH_SEED_PASSWORD || 'coach1234',
  role: 'player',
  avatar: '♞',
  bio: 'FIDE Coach & Positional Analyst',
  ratings: { bullet: 1850, blitz: 1920, rapid: 1980, classical: 2010, puzzle: 2040 },
});

if (db.data.puzzles.length < 100) {
  db.data.puzzles = build100Puzzles();
}

db.data.platformConfig = {
  ...db.data.platformConfig,
  subscriptionEnabled: CONFIG.SUBSCRIPTION_ENFORCEMENT,
  glicko2Enabled: true,
};

await db.save();

for (const [key, value] of Object.entries(db.data.platformConfig)) {
  await db.query(
    `INSERT INTO platform_config (key, value, updated_at)
     VALUES ($1, $2::jsonb, NOW())
     ON CONFLICT (key) DO NOTHING`,
    [key, JSON.stringify(value)],
  );
}

for (const plan of SUBSCRIPTION_PLANS) {
  await db.query(
    `INSERT INTO subscription_plans (id, name, billing_interval, price_minor, currency, entitlements, is_active)
     VALUES ($1,$2,$3,$4,$5,$6::jsonb,TRUE)
     ON CONFLICT (id) DO NOTHING`,
    [
      plan.id,
      plan.name,
      plan.billingInterval,
      plan.priceMinor,
      plan.currency,
      JSON.stringify(plan.entitlements),
    ],
  );
}

for (const course of INITIAL_COURSES) {
  await db.query(
    `INSERT INTO courses (id, title, description, category, difficulty, instructor, estimated_minutes, is_published, lessons)
     VALUES ($1,$2,$3,$4,$5,$6,$7,TRUE,$8::jsonb)
     ON CONFLICT (id) DO NOTHING`,
    [
      course.id,
      course.title,
      course.description,
      course.category,
      course.difficulty,
      course.instructor,
      course.estimatedMinutes,
      JSON.stringify(course.lessons),
    ],
  );
}

for (const drill of INITIAL_DRILLS) {
  await db.query(
    `INSERT INTO practice_drills (id, title, category, difficulty, fen, goal)
     VALUES ($1,$2,$3,$4,$5,$6)
     ON CONFLICT (id) DO NOTHING`,
    [drill.id, drill.title, drill.category, drill.difficulty, drill.fen, drill.goal],
  );
}

await db.query(
  `INSERT INTO clubs (id, name, description, visibility, owner_id, members)
   VALUES ($1,$2,$3,'public',$4,$5::jsonb)
   ON CONFLICT (id) DO NOTHING`,
  [
    'club-global-community',
    'PlayChessOnline Global Club',
    'Open community for daily tactics, friendly blitz matches, and game analysis.',
    adminUser.id,
    JSON.stringify([adminUser.id]),
  ],
);

await db.query(
  `INSERT INTO tournaments (id, name, description, format, time_control, status, max_players, total_rounds, current_round, participants, start_at)
   VALUES ($1,$2,$3,'swiss','5+0','upcoming',64,5,0,'[]'::jsonb,NOW() + INTERVAL '1 day')
   ON CONFLICT (id) DO NOTHING`,
  [
    'tour-weekly-blitz',
    'Weekly Blitz Swiss Open',
    'Five-round Swiss blitz tournament open to all registered players.',
  ],
);

console.log(
  `Seeded PostgreSQL successfully: ${db.data.users.length} users, ${db.data.puzzles.length} puzzles, ${SUBSCRIPTION_PLANS.length} plans, ${INITIAL_COURSES.length} courses, ${INITIAL_DRILLS.length} drills.`,
);
process.exit(0);
