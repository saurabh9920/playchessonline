import 'dotenv/config';

const isProd = process.env.NODE_ENV === 'production';
if (isProd && !process.env.JWT_SECRET) {
  throw new Error('JWT_SECRET environment variable must be set in production.');
}

export const CONFIG = {
  NODE_ENV: process.env.NODE_ENV || 'development',
  PORT: Number(process.env.PORT || 4000),
  JWT_SECRET: process.env.JWT_SECRET || 'playchessonline-super-secret-dev-key-2026',
  REFRESH_SECRET: process.env.REFRESH_SECRET || process.env.JWT_SECRET || 'playchessonline-refresh-dev-key-2026',
  DATABASE_URL: process.env.DATABASE_URL || '',
  REDIS_URL: process.env.REDIS_URL || '',
  LLM_PROVIDER: process.env.LLM_PROVIDER || 'none',
  LLM_API_KEY: process.env.LLM_API_KEY || '',
  LLM_MODEL: process.env.LLM_MODEL || 'gemini-2.5-flash',
  STRIPE_WEBHOOK_SECRET: process.env.STRIPE_WEBHOOK_SECRET || '',
  FIREBASE_PROJECT_ID: process.env.FIREBASE_PROJECT_ID || '',
  CORS_ORIGIN: process.env.CORS_ORIGIN || '*',
  // Subscription model is optional by default (set SUBSCRIPTION_ENFORCEMENT=true or toggle via admin config to enforce quotas)
  SUBSCRIPTION_ENFORCEMENT: process.env.SUBSCRIPTION_ENFORCEMENT === 'true',
  DEFAULT_ELO: 1200,
  TIME_CONTROLS: {
    '1+0': { label: 'Bullet 1 min', initialMs: 60_000, incrementMs: 0, category: 'bullet' },
    '2+1': { label: 'Bullet 2+1', initialMs: 120_000, incrementMs: 1_000, category: 'bullet' },
    '3+0': { label: 'Blitz 3 min', initialMs: 180_000, incrementMs: 0, category: 'blitz' },
    '3+2': { label: 'Blitz 3+2', initialMs: 180_000, incrementMs: 2_000, category: 'blitz' },
    '5+0': { label: 'Blitz 5 min', initialMs: 300_000, incrementMs: 0, category: 'blitz' },
    '10+0': { label: 'Rapid 10 min', initialMs: 600_000, incrementMs: 0, category: 'rapid' },
    '15+10': { label: 'Rapid 15+10', initialMs: 900_000, incrementMs: 10_000, category: 'rapid' },
    '30+0': { label: 'Classical 30 min', initialMs: 1_800_000, incrementMs: 0, category: 'classical' },
    'daily-1d': { label: 'Daily 1 day/move', initialMs: 86_400_000, incrementMs: 0, category: 'daily' },
    'daily-3d': { label: 'Daily 3 days/move', initialMs: 259_200_000, incrementMs: 0, category: 'daily' },
  },
  BOTS: [
    {
      id: 'bot-martin',
      name: 'Martin',
      rating: 400,
      depth: 1,
      randomness: 0.65,
      avatar: '🤖',
      tagline: 'Friendly beginner bot who loves to hang pieces.',
      personality: 'beginner',
    },
    {
      id: 'bot-elena',
      name: 'Elena',
      rating: 850,
      depth: 1,
      randomness: 0.3,
      avatar: '🦊',
      tagline: 'Casual club player learning tactics.',
      personality: 'casual',
    },
    {
      id: 'bot-nelson',
      name: 'Nelson',
      rating: 1300,
      depth: 2,
      randomness: 0.15,
      avatar: '🦅',
      tagline: 'Aggressive attacker who brings the Queen out early.',
      personality: 'aggressive',
    },
    {
      id: 'bot-antonio',
      name: 'Antonio',
      rating: 1650,
      depth: 2,
      randomness: 0.04,
      avatar: '🦁',
      tagline: 'Solid positional master with sharp tactical vision.',
      personality: 'positional',
    },
    {
      id: 'bot-hikaru',
      name: 'Grandmaster Nova',
      rating: 2200,
      depth: 3,
      randomness: 0.0,
      avatar: '👑',
      tagline: 'Relentless engine calculating deep tactical lines.',
      personality: 'master',
    },
  ],
};
