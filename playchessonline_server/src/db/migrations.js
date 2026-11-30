import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SCHEMA_PATH = path.join(__dirname, 'schema.sql');

const ADDITIVE_ALTERS = [
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS role TEXT NOT NULL DEFAULT 'player'`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS country TEXT NOT NULL DEFAULT 'US'`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar TEXT NOT NULL DEFAULT '♟️'`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS bio TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS preferred_language TEXT NOT NULL DEFAULT 'en'`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS experience_level TEXT NOT NULL DEFAULT 'beginner'`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS preferences JSONB NOT NULL DEFAULT '{"boardTheme":"green","pieceTheme":"classic","soundEnabled":true}'::jsonb`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS ratings JSONB NOT NULL DEFAULT '{"bullet":1200,"blitz":1200,"rapid":1200,"classical":1200,"puzzle":1200}'::jsonb`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS glicko2 JSONB NOT NULL DEFAULT '{}'::jsonb`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS stats JSONB NOT NULL DEFAULT '{"wins":0,"losses":0,"draws":0,"puzzlesSolved":0}'::jsonb`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS onboarding JSONB NOT NULL DEFAULT '{}'::jsonb`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS two_factor_enabled BOOLEAN NOT NULL DEFAULT FALSE`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS banned BOOLEAN NOT NULL DEFAULT FALSE`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS email_verified BOOLEAN NOT NULL DEFAULT FALSE`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ`,
  `ALTER TABLE users ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS rated BOOLEAN NOT NULL DEFAULT TRUE`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS is_bot_game BOOLEAN NOT NULL DEFAULT FALSE`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS initial_fen TEXT NOT NULL DEFAULT 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS opening_eco TEXT`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS opening_name TEXT`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS moves JSONB NOT NULL DEFAULT '[]'::jsonb`,
  `ALTER TABLE games ADD COLUMN IF NOT EXISTS current_version BIGINT NOT NULL DEFAULT 0`,
  `ALTER TABLE puzzles ADD COLUMN IF NOT EXISTS description TEXT NOT NULL DEFAULT ''`,
  `ALTER TABLE puzzles ADD COLUMN IF NOT EXISTS is_daily BOOLEAN NOT NULL DEFAULT FALSE`,
  `ALTER TABLE courses ADD COLUMN IF NOT EXISTS instructor TEXT NOT NULL DEFAULT 'PlayChessOnline Coach'`,
  `ALTER TABLE courses ADD COLUMN IF NOT EXISTS estimated_minutes INTEGER NOT NULL DEFAULT 20`,
  `ALTER TABLE messages ADD COLUMN IF NOT EXISTS read_at TIMESTAMPTZ`,
  `ALTER TABLE tournaments ADD COLUMN IF NOT EXISTS total_rounds INTEGER NOT NULL DEFAULT 5`,
  `ALTER TABLE tournaments ADD COLUMN IF NOT EXISTS current_round INTEGER NOT NULL DEFAULT 0`,
  `ALTER TABLE subscriptions ADD COLUMN IF NOT EXISTS current_period_end TIMESTAMPTZ`,
  `ALTER TABLE subscriptions ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ`,
  `ALTER TABLE reports ADD COLUMN IF NOT EXISTS game_id TEXT`,
  `ALTER TABLE reports ADD COLUMN IF NOT EXISTS report_type TEXT NOT NULL DEFAULT 'conduct'`,
];

/**
 * Runs idempotent PostgreSQL schema migrations from schema.sql + additive column upgrades.
 * @param {import('pg').Pool} pool
 */
export async function runMigrations(pool) {
  const sql = await fs.readFile(SCHEMA_PATH, 'utf8');
  await pool.query(sql);

  for (const stmt of ADDITIVE_ALTERS) {
    await pool.query(stmt);
  }

  await pool.query(
    `INSERT INTO schema_migrations (version)
     VALUES ($1)
     ON CONFLICT (version) DO NOTHING`,
    ['002_complete_platform_schema'],
  );
}
