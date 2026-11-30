import pg from 'pg';
import { CONFIG } from '../config.js';
import { runMigrations } from '../db/migrations.js';

const { Pool } = pg;

export const DEFAULT_PLATFORM_CONFIG = Object.freeze({
  maintenanceMode: false,
  allowRegistration: true,
  allowGuestPlay: true,
  stockfishDepth: 12,
  glicko2Enabled: true,
  aiCoachEnabled: true,
  subscriptionEnabled: CONFIG.SUBSCRIPTION_ENFORCEMENT,
  antiCheatAutoAssess: true,
});

class PostgresDatabase {
  constructor() {
    this.data = {
      users: [],
      puzzles: [],
      games: [],
      reports: [],
      ratingHistory: [],
      auditLogs: [],
      platformConfig: { ...DEFAULT_PLATFORM_CONFIG },
    };
    this.pool = null;
    this.isPostgres = false;
    this._testQueryHandler = null;
    this._saveQueue = Promise.resolve();
    this._reloadPromise = null;
    this._lastReloadAt = 0;
  }

  /**
   * Registers an in-memory SQL query handler strictly for automated unit tests.
   * Never used in production runtime.
   */
  setTestQueryHandler(handler) {
    this._testQueryHandler = handler;
  }

  /**
   * Executes a parameterized SQL query against PostgreSQL.
   * @param {string} sql
   * @param {any[]} params
   */
  async query(sql, params = []) {
    if (this._testQueryHandler) {
      return this._testQueryHandler(sql, params);
    }
    if (!this.isPostgres || !this.pool) {
      throw new Error('PostgreSQL is not initialized. Ensure db.init() succeeded with a valid DATABASE_URL.');
    }
    return this.pool.query(sql, params);
  }

  /**
   * Executes a callback inside a PostgreSQL transaction.
   * @template T
   * @param {(client: { query: Function }) => Promise<T>} fn
   * @returns {Promise<T>}
   */
  async withTransaction(fn) {
    if (this._testQueryHandler) {
      return fn({ query: this._testQueryHandler });
    }
    if (!this.isPostgres || !this.pool) {
      throw new Error('PostgreSQL is not initialized.');
    }
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async init() {
    if (!CONFIG.DATABASE_URL) {
      throw new Error('DATABASE_URL is required. Mock/local JSON storage has been disabled.');
    }

    const isLocalHost =
      CONFIG.DATABASE_URL.includes('localhost') ||
      CONFIG.DATABASE_URL.includes('127.0.0.1') ||
      CONFIG.DATABASE_URL.includes('sslmode=disable');

    const cleanUrl = CONFIG.DATABASE_URL
      .replace(/([?&])sslmode=[^&]+&?/, '$1')
      .replace(/[?&]$/, '');

    this.pool = new Pool({
      connectionString: cleanUrl,
      ssl: isLocalHost ? false : { rejectUnauthorized: false },
      max: 15,
      idleTimeoutMillis: 10000,
      connectionTimeoutMillis: 60000,
    });

    try {
      await this.pool.query('SELECT 1');
    } catch (err) {
      throw new Error(
        `Failed to connect to PostgreSQL (${err.message}). Verify DATABASE_URL, network/IP allowlist, and that your PostgreSQL service is running.`,
        { cause: err },
      );
    }
    this.isPostgres = true;

    await runMigrations(this.pool);
    await this.reload(true);
  }

  async reload(force = false) {
    if (!this.isPostgres || !this.pool) return;
    if (!force && Date.now() - this._lastReloadAt < 1000) {
      return;
    }
    if (this._reloadPromise) {
      return this._reloadPromise;
    }
    this._reloadPromise = (async () => {
      try {
        const [uRes, pRes, gRes, rRes, cfgRes] = await Promise.all([
          this.pool.query('SELECT * FROM users WHERE deleted_at IS NULL ORDER BY created_at ASC'),
          this.pool.query('SELECT * FROM puzzles'),
          this.pool.query('SELECT * FROM games ORDER BY created_at DESC LIMIT 500'),
          this.pool.query('SELECT * FROM reports ORDER BY created_at DESC LIMIT 200'),
          this.pool.query('SELECT key, value FROM platform_config'),
        ]);

        const mergedConfig = { ...DEFAULT_PLATFORM_CONFIG };
        for (const row of cfgRes.rows) {
          mergedConfig[row.key] = row.value;
        }

        this.data = {
          users: uRes.rows.map((r) => this.mapUserRow(r)),
          puzzles: pRes.rows.map((r) => ({
            id: r.id,
            title: r.title,
            theme: r.theme,
            rating: r.rating,
            fen: r.fen,
            moves: r.moves,
            description: r.description,
            isDaily: r.is_daily,
          })),
          games: gRes.rows.map((r) => this.mapGameRow(r)),
          reports: rRes.rows.map((r) => ({
            id: r.id,
            reporterId: r.reporter_id,
            reporterUsername: r.reporter_username,
            targetUserId: r.target_user_id,
            targetUsername: r.target_username,
            gameId: r.game_id || null,
            reportType: r.report_type || 'conduct',
            reason: r.reason,
            status: r.status,
            createdAt: r.created_at instanceof Date ? r.created_at.toISOString() : r.created_at,
          })),
          ratingHistory: this.data.ratingHistory || [],
          auditLogs: this.data.auditLogs || [],
          platformConfig: mergedConfig,
        };
        this._lastReloadAt = Date.now();
      } finally {
        this._reloadPromise = null;
      }
    })();

    return this._reloadPromise;
  }

  mapUserRow(r) {
    return {
      id: r.id,
      username: r.username,
      email: r.email,
      passwordHash: r.password_hash,
      role: r.role,
      country: r.country,
      avatar: r.avatar,
      bio: r.bio,
      preferredLanguage: r.preferred_language || 'en',
      experienceLevel: r.experience_level || 'beginner',
      preferences: r.preferences || { boardTheme: 'green', pieceTheme: 'classic', soundEnabled: true },
      ratings: r.ratings,
      glicko2: r.glicko2 || {},
      stats: r.stats,
      onboarding: r.onboarding || {},
      twoFactorEnabled: Boolean(r.two_factor_enabled),
      emailVerified: Boolean(r.email_verified),
      banned: Boolean(r.banned),
      createdAt: r.created_at instanceof Date ? r.created_at.toISOString() : r.created_at,
      updatedAt: r.updated_at instanceof Date ? r.updated_at.toISOString() : r.updated_at,
    };
  }

  mapGameRow(r) {
    return {
      id: r.id,
      whiteId: r.white_id,
      whiteUsername: r.white_username,
      whiteRating: r.white_rating,
      blackId: r.black_id,
      blackUsername: r.black_username,
      blackRating: r.black_rating,
      timeControl: r.time_control,
      category: r.category,
      rated: r.rated !== undefined ? Boolean(r.rated) : true,
      isBotGame: Boolean(r.is_bot_game),
      status: r.status,
      result: r.result,
      termination: r.termination,
      winner: r.winner,
      initialFen: r.initial_fen || 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      pgn: r.pgn,
      fen: r.fen,
      openingEco: r.opening_eco || null,
      openingName: r.opening_name || null,
      moves: r.moves,
      currentVersion: Number(r.current_version || 0),
      createdAt: r.created_at instanceof Date ? r.created_at.toISOString() : r.created_at,
      completedAt: r.completed_at instanceof Date ? r.completed_at.toISOString() : r.completed_at,
    };
  }

  /**
   * Records an audit log entry in PostgreSQL.
   */
  async logAudit({ id, actorId = null, action, resourceType, resourceId = null, metadata = {} }) {
    const entry = {
      id,
      actorId,
      action,
      resourceType,
      resourceId,
      metadata,
      createdAt: new Date().toISOString(),
    };
    this.data.auditLogs = [entry, ...(this.data.auditLogs || [])].slice(0, 200);
    await this.query(
      `INSERT INTO audit_logs (id, actor_id, action, resource_type, resource_id, metadata)
       VALUES ($1,$2,$3,$4,$5,$6::jsonb)`,
      [id, actorId, action, resourceType, resourceId, JSON.stringify(metadata)],
    ).catch((err) => console.error('audit_logs insert error:', err.message));
    return entry;
  }

  save() {
    if (this._testQueryHandler) {
      return Promise.resolve();
    }
    if (!this.isPostgres || !this.pool) {
      return Promise.reject(new Error('PostgreSQL is not initialized.'));
    }

    this._saveQueue = this._saveQueue
      .then(() => this._syncPostgres())
      .catch((err) => {
        console.error('PostgreSQL sync error:', err);
        throw err;
      });
    return this._saveQueue;
  }

  async _syncPostgres() {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');

      for (const u of this.data.users) {
        await client.query(
          `INSERT INTO users (
             id, username, email, password_hash, role, country, avatar, bio,
             preferred_language, experience_level, preferences, ratings, glicko2,
             stats, onboarding, two_factor_enabled, email_verified, banned, created_at, updated_at
           )
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11::jsonb,$12::jsonb,$13::jsonb,$14::jsonb,$15::jsonb,$16,$17,$18,$19,NOW())
           ON CONFLICT (id) DO UPDATE SET
             username = EXCLUDED.username,
             email = EXCLUDED.email,
             password_hash = EXCLUDED.password_hash,
             role = EXCLUDED.role,
             country = EXCLUDED.country,
             avatar = EXCLUDED.avatar,
             bio = EXCLUDED.bio,
             preferred_language = EXCLUDED.preferred_language,
             experience_level = EXCLUDED.experience_level,
             preferences = EXCLUDED.preferences,
             ratings = EXCLUDED.ratings,
             glicko2 = EXCLUDED.glicko2,
             stats = EXCLUDED.stats,
             onboarding = EXCLUDED.onboarding,
             two_factor_enabled = EXCLUDED.two_factor_enabled,
             email_verified = EXCLUDED.email_verified,
             banned = EXCLUDED.banned,
             updated_at = NOW()`,
          [
            u.id,
            u.username,
            u.email,
            u.passwordHash,
            u.role,
            u.country,
            u.avatar,
            u.bio || '',
            u.preferredLanguage || 'en',
            u.experienceLevel || 'beginner',
            JSON.stringify(u.preferences || {}),
            JSON.stringify(u.ratings || {}),
            JSON.stringify(u.glicko2 || {}),
            JSON.stringify(u.stats || {}),
            JSON.stringify(u.onboarding || {}),
            Boolean(u.twoFactorEnabled),
            Boolean(u.emailVerified),
            Boolean(u.banned),
            u.createdAt || new Date().toISOString(),
          ],
        );
      }

      const puzzleIds = this.data.puzzles.map((p) => p.id);
      if (puzzleIds.length > 0) {
        await client.query('DELETE FROM puzzles WHERE NOT (id = ANY($1::text[]))', [puzzleIds]);
      }

      for (const p of this.data.puzzles) {
        await client.query(
          `INSERT INTO puzzles (id, title, theme, rating, fen, moves, description, is_daily)
           VALUES ($1,$2,$3,$4,$5,$6::jsonb,$7,$8)
           ON CONFLICT (id) DO UPDATE SET
             title = EXCLUDED.title,
             theme = EXCLUDED.theme,
             rating = EXCLUDED.rating,
             fen = EXCLUDED.fen,
             moves = EXCLUDED.moves,
             description = EXCLUDED.description,
             is_daily = EXCLUDED.is_daily`,
          [
            p.id,
            p.title,
            p.theme,
            p.rating,
            p.fen,
            JSON.stringify(p.moves),
            p.description || '',
            Boolean(p.isDaily),
          ],
        );
      }

      for (const g of this.data.games) {
        await client.query(
          `INSERT INTO games (
             id, white_id, white_username, white_rating, black_id, black_username, black_rating,
             time_control, category, rated, is_bot_game, status, result, termination, winner,
             initial_fen, pgn, fen, opening_eco, opening_name, moves, current_version, created_at, completed_at
           )
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21::jsonb,$22,$23,$24)
           ON CONFLICT (id) DO UPDATE SET
             status = EXCLUDED.status,
             result = EXCLUDED.result,
             termination = EXCLUDED.termination,
             winner = EXCLUDED.winner,
             pgn = EXCLUDED.pgn,
             fen = EXCLUDED.fen,
             opening_eco = EXCLUDED.opening_eco,
             opening_name = EXCLUDED.opening_name,
             moves = EXCLUDED.moves,
             current_version = EXCLUDED.current_version,
             completed_at = EXCLUDED.completed_at`,
          [
            g.id,
            g.whiteId,
            g.whiteUsername,
            g.whiteRating,
            g.blackId,
            g.blackUsername,
            g.blackRating,
            g.timeControl,
            g.category || 'rapid',
            g.rated !== undefined ? Boolean(g.rated) : true,
            Boolean(g.isBotGame),
            g.status || 'completed',
            g.result || '*',
            g.termination || 'completed',
            g.winner || null,
            g.initialFen || 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
            g.pgn || '',
            g.fen,
            g.openingEco || null,
            g.openingName || null,
            JSON.stringify(g.moves || []),
            Number(g.currentVersion || 0),
            g.createdAt || new Date().toISOString(),
            g.completedAt || null,
          ],
        );
      }

      for (const r of this.data.reports) {
        await client.query(
          `INSERT INTO reports (id, reporter_id, reporter_username, target_user_id, target_username, game_id, report_type, reason, status, created_at)
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)
           ON CONFLICT (id) DO UPDATE SET
             status = EXCLUDED.status`,
          [
            r.id,
            r.reporterId,
            r.reporterUsername,
            r.targetUserId,
            r.targetUsername,
            r.gameId || null,
            r.reportType || 'conduct',
            r.reason,
            r.status,
            r.createdAt || new Date().toISOString(),
          ],
        );
      }

      await client.query('COMMIT');
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  sanitizeUser(user) {
    if (!user) return null;
    const { passwordHash, ...safe } = user;
    return safe;
  }
}

export const db = new PostgresDatabase();
