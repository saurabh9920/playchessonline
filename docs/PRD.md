# PlayChessOnline — Detailed Engineering PRD & Implementation Blueprint

**Version:** 2.2 (Flutter Clean Architecture + Node.js + React.js Edition)  
**Date:** November 27, 2026  
**Platforms:** Android, iOS, Web, macOS (Flutter) & Web Admin (React.js)  
**Product Scope:** Full chess ecosystem  
**Chess Engine:** `chess.js` / `package:chess` (rules) + Stockfish UCI + AI explanation layer  

---

## 1. PRODUCT OVERVIEW

### 1.1 Vision

Develop a comprehensive online chess ecosystem that allows users to:

- Play chess against global players in real time and daily/correspondence formats.
- Play against configurable computer opponents (personality bots & Stockfish skill levels).
- Analyse completed games with engine evaluations and move classifications.
- Understand mistakes and tactical opportunities via grounded AI coaching.
- Learn chess through structured interactive courses and endgame practice.
- Improve through rated puzzles, Puzzle Rush, and Puzzle Battle.
- Track ratings, opening performance, and tactical weaknesses.
- Join clubs, tournaments, and coaching classrooms.
- Administer and moderate the platform via a dedicated React.js admin portal.

### 1.2 Product Principles

1. **Chess correctness is mandatory.** All legal moves, threefold repetition, fifty-move rule, insufficient material, and promotions are validated deterministically.
2. **Server is authoritative for online games.** Clients never independently decide rated game results or clock outcomes.
3. **Every completed game is reusable for analysis.** Games persist full PGN, FEN snapshots, and clock timestamps.
4. **Learning is connected to actual gameplay.** Mistake retry and AI coaching link directly to weakness insights and lessons.
5. **AI explanations must be grounded in chess engine output.** LLMs never invent legal moves or evaluations; Stockfish and `chess.js` are the source of truth.
6. **Mobile and web must provide consistent game functionality.** Shared API contracts and Socket.IO event schemas ensure parity across Flutter and React clients.
7. **Security, fair play, and data integrity are core requirements.**

### 1.3 User Roles

| Role | Permissions |
| :--- | :--- |
| **Guest** | Play limited casual/bot games and daily puzzles |
| **Registered User** | Standard platform access (rated games, history, basic analysis, puzzles, social) |
| **Premium User** | Unlimited Game Review, deep Stockfish analysis, AI Coach, full courses, Puzzle Rush/Battle |
| **Coach** | Manage assigned students, shared analysis, and classroom lessons |
| **Club Admin** | Manage club profile, members, discussions, and club tournaments |
| **Tournament Organizer** | Create, configure, and manage tournaments and pairings |
| **Moderator** | Review abuse/cheat reports, chat logs, and issue suspensions |
| **Content Manager** | Manage puzzles, courses, lessons, videos, and achievements |
| **Administrator** | Manage platform operations, users, billing, and live games |
| **Super Admin** | Complete administrative and system configuration access |

---

## 2. PRODUCT MODULES & CURRENT CODEBASE STATUS

| # | Module | Current Status in Repo | Target v2.1 Scope |
| :-: | :--- | :--- | :--- |
| 1 | Authentication & identity | `Implemented (MVP)` (`auth.js`, `auth_screen.dart`) | JWT + refresh token rotation, OAuth (Google/Apple), 2FA, email verification |
| 2 | User profile & onboarding | `Partial` (`users.js`, `profile_screen.dart`) | 5-step onboarding, experience/goal selection, provisional rating calibration |
| 3 | Home dashboard | `Implemented (MVP)` (`home_shell.dart`) | Quick Play, Daily Puzzle, streak, learning progress, friends activity |
| 4 | Chessboard & rules engine | `Implemented (MVP)` (`chessEngine.js`, `interactive_chess_board.dart`) | Premoves, arrow/square annotations, board/piece themes, accessibility |
| 5 | Online multiplayer | `Implemented (MVP)` (`matchmaking.js`, `play_screen.dart`) | Socket.IO Redis adapter, reconnect recovery, draw offers, server-authoritative clocks |
| 6 | Matchmaking | `Implemented (MVP)` (Quick Play & friend codes) | Rating-band expansion, fair-play pool separation, rematch flow |
| 7 | Computer opponents | `Implemented (MVP)` (5 AI bots) | Personality bots + Stockfish UCI depth/ELO throttling |
| 8 | Rating & ranking | `Implemented (MVP)` (`elo.js`) | Per-time-control Glicko-2 ratings, rating deviation, leaderboards |
| 9 | Game history | `Implemented (MVP)` (`games.js`) | Composite-indexed history with filters, PGN/FEN export |
| 10 | Game Review | `Partial` (`analysis_screen.dart`) | Accuracy %, move classifications, critical moments, mistake retry |
| 11 | Stockfish analysis | `Planned` | Node.js UCI worker pool via BullMQ, multi-PV, Syzygy tablebases |
| 12 | AI chess coach | `Planned` | LLM explanation layer grounded in Stockfish PV & `chess.js` validation |
| 13 | Analysis board | `Partial` (`analysis_screen.dart`) | Position editor, custom FEN setup, saved variations & annotations |
| 14 | Opening explorer | `Planned` | ECO classification, master/player stats, win/draw/loss tree |
| 15 | Chess puzzles | `Implemented (MVP)` (`puzzles.js`, `puzzles_screen.dart`) | Rated puzzles, theme filtering, spaced repetition |
| 16 | Puzzle Rush | `Planned` | 3-minute / 5-minute / Survival modes with live streak tracking |
| 17 | Puzzle Battle | `Planned` | Real-time 1v1 Socket.IO puzzle race |
| 18 | Learning & courses | `Planned` | Structured courses, interactive board lessons, quizzes |
| 19 | Practice & endgames | `Planned` | Checkmate drills, theoretical endgames vs Stockfish |
| 20 | Player statistics & insights | `Planned` | Rating graphs, opening win rates, tactical/endgame weakness breakdown |
| 21 | Friends & messaging | `Planned` | Friend requests, online presence, direct messaging, challenges |
| 22 | Clubs & communities | `Planned` | Public/private clubs, member roles, discussions, club matches |
| 23 | Tournaments | `Planned` | Arena & Swiss formats, automated pairings, live standings |
| 24 | Classroom & coaching | `Planned` | Shared live board, student assignments, coach roster |
| 25 | Achievements & gamification | `Planned` | Badges, streaks, XP, seasonal milestones |
| 26 | Subscription & billing | `Planned` | Free/Gold/Platinum/Diamond tiers, Stripe/App Store/Play Billing webhooks |
| 27 | Notifications | `Planned` | In-app, push (FCM/APNs), email digests |
| 28 | Admin portal | `Implemented (MVP)` (`playchessonline_admin`) | Full React.js admin portal for users, games, content, billing, config |
| 29 | Moderation & anti-cheat | `Partial` (`admin.js` reports/bans) | Engine correlation detection, report queue, audit logs |
| 30 | Platform config & observability | `Planned` | Feature flags, Pino structured logs, Sentry, OpenTelemetry metrics |

---

## 3. TECHNOLOGY STACK (FLUTTER + NODE.JS + REACT.JS)

### 3.1 Cross-Platform Client (`playchessonline_app`) — Feature-First Clean Architecture

- **Framework & Targets:** Flutter (Dart `>=3.4.0 <4.0.0`) targeting **Android, iOS, Web, and macOS** from a single codebase with responsive layouts (`LayoutBuilder`, adaptive navigation rail on Web/macOS vs. bottom navigation on Android/iOS).
- **Architecture:** **Feature-First Clean Architecture** (migrating from current `lib/ui/features/*` + `lib/data/*` MVVM layout):
  ```text
  lib/
  ├── core/                     # Shared theme, routing, network (Dio/Socket.IO), error/failure types, chess widgets
  ├── features/
  │   ├── auth/                 # domain/ (entities, repos, usecases), data/ (models, datasources, repo_impl), presentation/
  │   ├── onboarding/
  │   ├── home/
  │   ├── play/                 # Online multiplayer, matchmaking, bots, friend challenges
  │   ├── analysis/             # Game Review, Stockfish eval, AI Coach, Position Editor, Opening Explorer
  │   ├── puzzles/              # Rated puzzles, Puzzle Rush, Puzzle Battle
  │   ├── learn/                # Courses, interactive lessons, endgame practice
  │   ├── insights/             # Ratings, opening analytics, weakness breakdown
  │   ├── social/               # Friends, messaging, clubs
  │   ├── tournaments/
  │   ├── profile/              # Public/personal profile, settings, security
  │   └── subscription/
  └── main.dart
  ```
- **Layer Rules:**
  - `domain/`: Pure Dart entities, abstract repository contracts, and use cases (no Flutter or HTTP/Socket dependencies).
  - `data/`: DTOs/JSON models, remote (`dio` / `socket_io_client`) & local (`drift`/SQLite, `flutter_secure_storage`) data sources, and repository implementations.
  - `presentation/`: `flutter_riverpod` state notifiers/controllers, screens, and feature widgets.
- **Navigation:** `go_router` for declarative routing, deep linking (Android App Links / iOS Universal Links), and Web/macOS URL synchronization.
- **Chess Logic:** `package:chess` for client-side legal move hints, SAN/FEN parsing, and offline board state.
- **Local & Secure Storage:** `flutter_secure_storage` for JWT & refresh tokens (Keychain on iOS/macOS, Keystore on Android); local SQLite (`drift` / `sqflite`) for offline puzzles and cached lessons.

### 3.2 Admin Portal & Web (`playchessonline_admin`) — React.js

- **Admin Portal (`playchessonline_admin`):** React.js 19 + TypeScript + Vite (or React SPA) + React Router + Tailwind CSS + `lucide-react` icons.
- **State & Data Fetching:** `@tanstack/react-query` for server state, caching, pagination, and mutations; `zustand` for client UI/session state.
- **Real-Time & Chess:** `socket.io-client` (live game monitoring & termination) + `chess.js` (admin PGN/FEN board inspection).
- **Player Web Access:** Served via Flutter Web (`playchessonline_app` web target) with optional React.js landing/marketing pages if needed.

### 3.3 Backend (`playchessonline_server`)

- **Runtime & Framework:** Node.js 20+ (ESM `"type": "module"`) + Express 4 (`src/index.js`).
- **Real-Time Engine:** Socket.IO 4 (`src/socket/matchmaking.js`) with `@socket.io/redis-adapter` for multi-instance horizontal scaling.
- **Database & ORM/Driver:** PostgreSQL (`pg` driver) with versioned SQL migrations (Prisma, Drizzle, or `node-pg-migrate`). *(Replaces MVP `data/db.json` file store in `src/store/db.js` for production).*
- **Cache & Queues:** Redis + **BullMQ** for background Stockfish analysis jobs, AI explanation generation, email dispatch, and tournament round scheduling.
- **Validation & Auth:** `zod` for request/socket payload schemas, `jsonwebtoken` (short-lived access + rotating refresh tokens), `bcryptjs` for password hashing.
- **Chess Logic:** `chess.js` (`src/engines/chessEngine.js`) for authoritative move validation, PGN/FEN generation, and draw detection.

### 3.4 Chess Infrastructure (Node.js + Stockfish)

- **Engine:** Stockfish binary managed by a Node.js UCI worker pool (`child_process.spawn` with line-buffered stdout/stdin UCI protocol parser).
- **Rules & Notation:** `chess.js` for backend chess rules, PGN parsing, and FEN validation.
- **Analysis Workers:** BullMQ workers running isolated Stockfish processes with configurable `Threads`, `Hash`, `MultiPV`, and `depth`/`movetime`.
- **Puzzle Validation:** Automated script/worker verifying single best-move uniqueness via Stockfish MultiPV.
- **Optional:** Syzygy 5/6/7-piece endgame tablebases mounted on worker nodes.

### 3.5 AI Infrastructure

- **Provider Abstraction:** Node.js service wrapping LLM providers (Gemini / OpenAI / Anthropic) behind a unified interface.
- **Structured Prompts:** JSON-schema constrained outputs grounded in FEN, side to move, played move, Stockfish best move, eval delta, and principal variation (PV).
- **Explanation Validation:** Every move/variation mentioned by the LLM is parsed and verified against `chess.js` from the target FEN before returning to the client. **AI must never independently invent legal moves.**
- **Caching & Limits:** Cache responses in PostgreSQL (`ai_explanations`) + Redis keyed by `(input_hash, prompt_version)`; enforce per-tier daily/monthly quotas.

### 3.6 Infrastructure & Manual Deployment

- **Manual / Bare-Metal / VM Deployment (No Docker):**
  - **Node.js Processes:** Run `playchessonline_server` API/Socket.IO and BullMQ Stockfish workers directly on the host via **PM2** (cluster/fork mode) or `systemd` services.
  - **Reverse Proxy & TLS:** **Nginx** terminating TLS (Let's Encrypt/Certbot), proxying REST/WebSocket (`Upgrade` + `Connection` headers) to Node.js, and serving static builds of the React.js Admin Portal and Flutter Web app.
  - **Data Stores:** Native or managed **PostgreSQL** (with automated `pg_dump` / WAL backups) and **Redis** (AOF/RDB persistence).
  - **Engine Binary:** Native **Stockfish** binary installed on worker hosts and invoked by Node.js workers.
  - **Client Builds:** Manual/scripted builds for Android (`flutter build apk/appbundle`), iOS (`flutter build ipa`), macOS (`flutter build macos`), Flutter Web (`flutter build web`), and React.js Admin (`npm run build`).
  - **Storage & Observability:** S3-compatible object storage (avatars, course media, PGN archives), Pino structured JSON logs, Sentry error tracking, and OpenTelemetry metrics/tracing.

---

## 4. SCREEN-BY-SCREEN SPECIFICATION

### 4.1 Authentication Screens
- **AUTH-01 (Splash):** Product logo, brand background, loading indicator, version info. Validates stored session token, loads remote config, routes to Home or Welcome.
- **AUTH-02 (Welcome):** Sign in, Create account, Continue as guest, Google auth, Apple auth.
- **AUTH-03 (Registration):** Username (unique), Email (valid), Password (policy), Confirm password, Terms acceptance.
- **AUTH-04 (Login):** Email or username, Password, Remember session, Forgot password.
- **AUTH-05 (Password Reset):** Email input, reset request, confirmation message, secure token reset flow.
- **AUTH-06 (Verification):** Verification status, resend verification, expiration handling.

### 4.2 Onboarding Screens
- **ONB-01 (Experience Selection):** Beginner, Casual, Intermediate, Advanced, Expert.
- **ONB-02 (Goals):** Improve rating, Learn chess, Play competitively, Practice tactics, Study openings.
- **ONB-03 (Time Control Preference):** Bullet, Blitz, Rapid, Daily, Classical.
- **ONB-04 (Profile Setup):** Username, Avatar, Bio, Optional country & language.
- **ONB-05 (Initial Rating Setup):** Select approximate experience, explain provisional rating, optional calibration games.

### 4.3 Home Screens
- **HOME-01 (Dashboard):** Greeting & avatar, Quick Play, Play Computer, Daily Puzzle, Rating summary, Recent games, Learning progress, Daily streak, Recommended training, Friends activity.
- **HOME-02 (Quick Play Setup):** Game type, Time control, Rated/unrated, Color preference → Find opponent.
- **HOME-03 (Activity):** Recent games, Friend activities, Achievements, Tournament updates.

### 4.4 Playing Screens
- **PLAY-01 (Play Selection):** Play Online, Play Computer, Play a Friend, Daily Chess, Chess Variants, Tournaments.
- **PLAY-02 (Matchmaking):** Selected time control, Rated status, Searching animation, Search duration, Cancel button. States: Searching, Match found, Match rejected, Search timeout, Network error, Cancelled.
- **PLAY-03 (Game Board):** Top/Bottom player banners (avatar, username, rating, live clock), interactive chessboard (last-move highlight, legal-move dots, check indicator), side panel (move history, captured pieces, Offer draw, Resign, Flip board, Settings, Opponent profile).
- **PLAY-04 (Game Result):** Winner, Result type, Rating change, Move count, Game duration, Rematch, Analyse game, Return Home.
- **PLAY-05 (Game History):** Filters (Time control, Result, Color, Date, Opponent, Rated/unrated); list items with Opponent, Result, Date, Opening, Rating change.
- **PLAY-06 (Bot Selection):** Bot cards, Difficulty, Personality, Bot profile, Start game.
- **PLAY-07 (Friend Challenge):** Search friends / challenge code, Configure game, Send invitation, Invitation status.

### 4.5 Game Review Screens
- **REVIEW-01 (Review Overview):** White/Black accuracy, Result, Opening, Performance summary, Move classifications (Brilliant, Great, Best, Excellent, Good, Inaccuracy, Mistake, Blunder, Missed Win), Critical moments.
- **REVIEW-02 (Move Analysis):** Chessboard, Move list, Evaluation bar, Selected move classification, Played vs. Recommended move, Engine PV, Explanation.
- **REVIEW-03 (Mistake Retry):** Load original position → hide best move → prompt user → validate → hint if needed → reveal continuation → record training result.
- **REVIEW-04 (AI Explanation):** Position summary, What happened, Why inaccurate, Best continuation, Tactical concept, Alternative lines, Follow-up Q&A.

### 4.6 Analysis Board Screens
- **ANALYSIS-01 (Analysis Workspace):** Interactive board, Move navigation, Engine toggle, Eval bar, Principal variation, Candidate moves, Depth & nodes, Board flip.
- **ANALYSIS-02 (Position Editor):** Piece palette, Drag-and-drop setup, Side to move, Castling rights, En passant, FEN input, Validation.
- **ANALYSIS-03 (Opening Explorer):** Opening name, Moves, Game count, Win/draw/loss bars, Popular continuations, Historical games.
- **ANALYSIS-04 (Saved Analysis):** Saved positions, Personal annotations, Variations, FEN/PGN export.

### 4.7 Puzzle Screens
- **PUZZLE-01 (Puzzle Home):** Daily puzzle, Rated puzzles, Puzzle Rush, Puzzle Battle, Custom training.
- **PUZZLE-02 (Puzzle Solving):** Chessboard, Difficulty, Puzzle rating, Instructions, Hint, Move validation, Result feedback, Solution explanation.
- **PUZZLE-03 (Puzzle Rush):** Countdown, Current score, Mistake count (3-strike or survival), Puzzle board, Result screen, Personal record.
- **PUZZLE-04 (Puzzle Battle):** Opponent info, Shared timer, Live scores, Puzzle board, Competition status, Result.
- **PUZZLE-05 (Puzzle History):** Attempts, Accuracy, Rating progress, Difficulty history, Weakness categories.

### 4.8 Learning Screens
- **LEARN-01 (Learning Home):** Categories: Beginner, Tactics, Strategy, Openings, Middlegame, Endgame, Advanced.
- **LEARN-02 (Course Detail):** Description, Instructor, Difficulty, Lessons list, Estimated duration, Progress.
- **LEARN-03 (Interactive Lesson):** Lesson content, Chessboard, Question, Hint, Answer validation, Explanation, Next lesson.
- **LEARN-04 (Lesson Results):** Completion, Correct/incorrect counts, Score, Recommendations.
- **LEARN-05 (Practice):** Checkmate exercises, Endgame exercises, Tactical positions, Opening drills.

### 4.9 Insights Screens
- **INSIGHT-01 (Overview):** Current ratings, Highest rating, Win rate, Accuracy, Games played, Recent performance.
- **INSIGHT-02 (Rating Analytics):** Rating graph, Time-control filters, Peak rating, Recent changes.
- **INSIGHT-03 (Opening Analytics):** Most-played openings, Win %, Performance by color, Weakest openings.
- **INSIGHT-04 (Weakness Analysis):** Tactical, Opening, Endgame, Middlegame performance + Training recommendations.

### 4.10 Social Screens
- **SOCIAL-01 (Friends):** Search, Requests, Online friends, Challenges.
- **SOCIAL-02 (Messaging):** Conversation list, Message history, Text messages, Read status, Block/report.
- **SOCIAL-03 (Clubs):** Explore, Join, Details, Members, Discussions, Club tournaments.
- **SOCIAL-04 (Club Management):** Create club, Member approval, Admin permissions, Club settings.

### 4.11 Tournament Screens
- **TOUR-01 (Tournament Discovery):** Active, Upcoming, Completed, Private.
- **TOUR-02 (Tournament Details):** Rules, Time control, Participants, Schedule, Register.
- **TOUR-03 (Tournament Lobby):** Pairings, Standings, Countdown, Tournament info.
- **TOUR-04 (Results):** Rankings, Points, Wins, Tie-breaks, Game history.

### 4.12 Profile & Settings Screens
- **PROFILE-01 (Public Profile):** Avatar, Username, Ratings, Achievements, Game stats, Recent games.
- **PROFILE-02 (Personal Profile):** Edit profile, Privacy, Preferences.
- **SETTINGS-01 (Preferences):** Board themes, Piece themes, Sound, Animation, Language, Notifications, Privacy, Accessibility.
- **SETTINGS-02 (Security):** Change password, Active sessions, Login history, Two-factor authentication, Account deletion.

### 4.13 Subscription Screens
- **SUB-01 (Membership Comparison):** Free, Gold, Platinum, Diamond.
- **SUB-02 (Checkout):** Selected plan, Billing cycle, Payment method, Tax & total, Confirmation.
- **SUB-03 (Subscription Management):** Current plan, Renewal date, Cancel, Upgrade, Payment history.

### 4.14 Administration Portal (`playchessonline_admin` — React.js)
- **ADMIN-01 (Dashboard):** Registered users, Active users, Games, Revenue, Subscriptions, Reports.
- **ADMIN-02 (User Management):** Search, Profile, Account status, Suspension, Ban, Account history, Rating adjustment.
- **ADMIN-03 (Game Management):** Search game, PGN viewer, Result inspection, Live termination, Report review.
- **ADMIN-04 (Content Management):** Courses, Lessons, Puzzles CRUD, Videos, Achievements.
- **ADMIN-05 (Tournament Management):** Create, Configure, Monitor, Cancel, Publish results.
- **ADMIN-06 (Moderation):** Reports, Chat review, Abuse reports, Cheating reports, Moderator actions.
- **ADMIN-07 (Billing):** Membership plans, Payment records, Refund records, Subscription status.
- **ADMIN-08 (Platform Configuration):** Feature flags, Rating config, Matchmaking settings, Notification templates, Engine settings, System health.

---

## 5. USER JOURNEYS

### 5.1 New User Journey
1. Open Flutter/React app → Select registration → Register (email or OAuth) → Verify email → Complete onboarding (`ONB-01`..`ONB-05`) → Reach Home dashboard → Play first game → Complete game → Open Game Review → Receive first improvement recommendation.

### 5.2 Online Game Journey
1. Select Play Online → Choose time control & rated/unrated → Start matchmaking (`socket.emit('queue:join')`) → Receive opponent (`match:found`) → Both clients load initial FEN → Synchronized server clocks → Exchange legal moves (`game:move`) → Server detects termination → Persist result & PGN → Update ratings atomically → Display `PLAY-04`.

### 5.3 Game Review Journey
1. Open game history → Select completed game → Request review (`POST /api/games/:id/review`) → Server enqueues BullMQ `analysis_jobs` item → Stockfish worker analyses plies → Classify moves & compute accuracy → Generate AI explanations for critical moments → Save `game_analyses` & `move_analyses` → Display `REVIEW-01` → User retries mistakes (`REVIEW-03`).

### 5.4 AI Coaching Journey
1. Open reviewed position → Select Ask Coach → Node.js backend loads FEN, Stockfish eval, and candidate PV → Send structured prompt to LLM → Validate all chess moves in LLM output with `chess.js` → Return grounded explanation → Support follow-up questions.

### 5.5 Puzzle Journey
1. Open Puzzle Home → Select category → Load validated puzzle → Submit move → Validate against solution sequence (including opponent auto-replies) → Update puzzle rating & stats.

### 5.6 Tournament Journey
1. Discover tournament → Register → Wait for start → Receive pairing via Socket.IO → Play assigned game → Submit result → Update standings → Repeat rounds → Display final rankings.

### 5.7 Subscription Journey
1. Open membership page → Compare plans → Select plan & billing cycle → Checkout → Verify provider webhook (Stripe/Apple/Google) idempotently → Activate entitlements → Confirm subscription.

---

## 6. CORE CHESS BUSINESS RULES

### 6.1 Authoritative Game State
The Node.js server is the authority for all rated online games. Every submitted move must:
1. Be submitted by the authenticated player whose turn it is.
2. Reference the expected `current_version` (optimistic concurrency check).
3. Pass `chess.js` legal move validation.
4. Update the position and `current_version` atomically.
5. Deduct elapsed time and apply increment on the authoritative server clock.
6. Broadcast a sequenced `game_events` payload to both Socket.IO clients.

### 6.2 Game Termination
Support: Checkmate, Stalemate, Resignation, Timeout, Draw agreement, Draw claims (threefold repetition, 50-move rule), Automatic draw rules (insufficient material, 5-fold/75-move), Abandoned game handling, and Administrative termination.

### 6.3 Rating Updates
Migrate from standard Elo (`src/engines/elo.js`) to **Glicko-2** (configurable per time control: bullet, blitz, rapid, daily). Store `old_rating`, `new_rating`, `rating_deviation`, `volatility`, `game_id`, and `created_at`. Rating updates must run inside a database transaction and be idempotent per `game_id`.

### 6.4 PGN Storage
Persist full PGN headers (Event, Site, Date, White, Black, Result, TimeControl, InitialFEN, ECO/Opening), SAN moves, UCI moves, per-ply `clock_remaining_ms`, and opening identification.

---

## 7. STOCKFISH & AI ARCHITECTURE

### 7.1 Stockfish Responsibilities (Node.js UCI Worker)
Stockfish handles position evaluation (centipawns / mate-in-N), best move calculation, MultiPV candidate variations, and tactical evaluation. It does not generate natural-language explanations.

### 7.2 Analysis Workflow
1. Receive `game_id` / PGN → 2. Parse & validate move sequence with `chess.js` → 3. Replay positions → 4. Send FENs to Stockfish UCI pool (`position fen ...`, `go depth N`) → 5. Store `evaluation_before`, `evaluation_after`, `best_move`, `principal_variation`, `depth`, `nodes` → 6. Classify moves by win-probability / centipawn loss → 7. Detect critical moments → 8. Trigger AI explanation generation → 9. Mark `analysis_jobs` as `completed`.

### 7.3 Analysis Job States
`pending` → `queued` → `running` → `completed` | `failed` | `cancelled`

### 7.4 AI Explanation Contract
- **Input:** `fen`, `side_to_move`, `previous_move`, `played_move`, `best_move`, `evaluation_before`, `evaluation_after`, `principal_variation`, `tactical_motifs`, `game_context`.
- **Output (JSON):** `explanation`, `concept`, `best_move_rationale`, `played_move_consequences`, `suggested_practice_topic`.

### 7.5 AI Safeguards
- Never invent moves or engine evaluations.
- Validate all suggested SAN/UCI sequences against `chess.js`.
- Provide deterministic template fallback if LLM call fails or times out.
- Enforce subscription entitlements and strip unnecessary PII before calling external LLM APIs.

### 7.6 Stockfish Licensing
Stockfish is distributed under **GPL-3.0**. Before commercial distribution, review exact GPL-3.0 obligations for bundling or communicating with the engine binary and source distribution requirements.

---

## 8. DATABASE SCHEMA (POSTGRESQL)

All primary keys use `UUID`. All timestamps use UTC `TIMESTAMPTZ`. Monetary values use `BIGINT` minor units (e.g., cents).

### 8.1 Identity
- `users`: `id (PK)`, `email (UNIQUE)`, `username (UNIQUE)`, `password_hash`, `email_verified`, `status (ENUM)`, `role`, `created_at`, `updated_at`, `deleted_at`
- `user_profiles`: `user_id (PK/FK)`, `display_name`, `avatar_url`, `bio`, `country_code`, `preferred_language`, `experience_level`, `created_at`
- `auth_accounts`: `id (PK)`, `user_id (FK)`, `provider`, `provider_user_id`, `created_at` — `UNIQUE(provider, provider_user_id)`
- `user_sessions`: `id (PK)`, `user_id (FK)`, `refresh_token_hash`, `device_info (JSONB)`, `expires_at`, `revoked_at`

### 8.2 Ratings
- `user_ratings`: `id (PK)`, `user_id (FK)`, `rating_type`, `rating (DOUBLE PRECISION)`, `rating_deviation (DOUBLE PRECISION)`, `volatility (DOUBLE PRECISION)`, `games_played (INT)`, `updated_at` — `UNIQUE(user_id, rating_type)`
- `rating_history`: `id (PK)`, `user_id (FK)`, `game_id (FK)`, `rating_type`, `old_rating`, `new_rating`, `change`, `created_at`

### 8.3 Games
- `games`: `id (PK)`, `white_user_id (FK NULL)`, `black_user_id (FK NULL)`, `game_type`, `time_control (JSONB)`, `rated (BOOL)`, `status`, `result`, `termination_reason`, `initial_fen`, `final_fen`, `pgn`, `opening_id`, `current_version (BIGINT)`, `started_at`, `completed_at`
- `game_moves`: `id (PK)`, `game_id (FK)`, `ply (INT)`, `move_number (INT)`, `player_color`, `uci`, `san`, `fen_before`, `fen_after`, `clock_remaining_ms (BIGINT)`, `created_at` — `UNIQUE(game_id, ply)`
- `game_participants`: `id (PK)`, `game_id (FK)`, `user_id (FK)`, `color`, `connection_status`, `joined_at`
- `game_events`: `id (PK)`, `game_id (FK)`, `sequence_number (BIGINT)`, `event_type`, `payload (JSONB)`, `created_at` — `UNIQUE(game_id, sequence_number)`

### 8.4 Analysis
- `analysis_jobs`: `id (PK)`, `game_id (FK)`, `requested_by (FK)`, `engine_version`, `configuration (JSONB)`, `status`, `progress (INT)`, `error_message`, `created_at`, `completed_at`
- `game_analyses`: `id (PK)`, `game_id (FK)`, `analysis_job_id (FK)`, `white_accuracy (NUMERIC)`, `black_accuracy (NUMERIC)`, `summary (JSONB)`, `created_at`
- `move_analyses`: `id (PK)`, `game_id (FK)`, `ply (INT)`, `evaluation_before (NUMERIC)`, `evaluation_after (NUMERIC)`, `best_move`, `played_move`, `classification`, `depth (INT)`, `nodes (BIGINT)`, `principal_variation (JSONB)`, `explanation` — `UNIQUE(game_id, ply, analysis_job_id)`
- `ai_explanations`: `id (PK)`, `move_analysis_id (FK NULL)`, `user_id (FK)`, `model_provider`, `model_name`, `prompt_version`, `input_hash`, `explanation (JSONB)`, `token_usage (JSONB)`, `created_at`

### 8.5 Puzzles
- `puzzles`: `id (PK)`, `fen`, `solution (JSONB)`, `rating (INT)`, `rating_deviation (INT)`, `themes (TEXT[])`, `source`, `difficulty`, `is_active (BOOL)`, `created_at`
- `puzzle_attempts`: `id (PK)`, `puzzle_id (FK)`, `user_id (FK)`, `submitted_moves (JSONB)`, `is_correct (BOOL)`, `time_taken_ms (BIGINT)`, `rating_before (INT)`, `rating_after (INT)`, `created_at`
- `puzzle_ratings`: `id (PK)`, `user_id (FK)`, `rating (INT)`, `updated_at`
- `puzzle_rush_sessions`: `id (PK)`, `user_id (FK)`, `mode`, `score (INT)`, `mistakes (INT)`, `duration_seconds (INT)`, `completed_at`

### 8.6 Learning
- `courses`: `id (PK)`, `title`, `description`, `difficulty`, `thumbnail_url`, `is_published (BOOL)`
- `lessons`: `id (PK)`, `course_id (FK)`, `title`, `content (JSONB)`, `sequence_number (INT)`, `lesson_type`
- `lesson_progress`: `id (PK)`, `user_id (FK)`, `lesson_id (FK)`, `progress (JSONB)`, `score (NUMERIC)`, `status`, `completed_at`

### 8.7 Social
- `friendships`: `id (PK)`, `requester_id (FK)`, `receiver_id (FK)`, `status`, `created_at`
- `conversations`: `id (PK)`, `conversation_type`, `created_at`
- `conversation_members`: `conversation_id (FK)`, `user_id (FK)`
- `messages`: `id (PK)`, `conversation_id (FK)`, `sender_id (FK)`, `content`, `created_at`, `edited_at`
- `clubs`: `id (PK)`, `name`, `description`, `visibility`, `owner_id (FK)`
- `club_members`: `id (PK)`, `club_id (FK)`, `user_id (FK)`, `role`, `joined_at`

### 8.8 Tournaments
- `tournaments`: `id (PK)`, `name`, `description`, `format`, `time_control (JSONB)`, `status`, `registration_start`, `start_at`, `max_players (INT)`
- `tournament_entries`: `id (PK)`, `tournament_id (FK)`, `user_id (FK)`, `status`, `registered_at`
- `tournament_rounds`: `id (PK)`, `tournament_id (FK)`, `round_number (INT)`, `status`
- `tournament_pairings`: `id (PK)`, `round_id (FK)`, `game_id (FK)`, `white_user_id (FK)`, `black_user_id (FK)`, `result`

### 8.9 Billing
- `subscription_plans`: `id (PK)`, `name`, `billing_interval`, `price_minor (BIGINT)`, `currency`, `entitlements (JSONB)`, `is_active (BOOL)`
- `subscriptions`: `id (PK)`, `user_id (FK)`, `plan_id (FK)`, `provider`, `provider_subscription_id`, `status`, `current_period_start`, `current_period_end`, `cancelled_at`
- `payments`: `id (PK)`, `user_id (FK)`, `subscription_id (FK NULL)`, `provider_payment_id`, `amount_minor (BIGINT)`, `currency`, `status`, `created_at`
- `payment_webhook_events`: `id (PK)`, `provider`, `provider_event_id`, `payload (JSONB)`, `processed_at` — `UNIQUE(provider, provider_event_id)`

### 8.10 Notifications & Moderation
- `notifications`: `id (PK)`, `user_id (FK)`, `notification_type`, `payload (JSONB)`, `read_at`, `created_at`
- `reports`: `id (PK)`, `reporter_id (FK)`, `reported_user_id (FK)`, `game_id (FK NULL)`, `report_type`, `description`, `status`, `created_at`
- `moderation_actions`: `id (PK)`, `moderator_id (FK)`, `target_user_id (FK)`, `action_type`, `reason`, `created_at`
- `audit_logs`: `id (PK)`, `actor_id (FK NULL)`, `action`, `resource_type`, `resource_id`, `metadata (JSONB)`, `created_at`

### 8.11 Database Rules
- Index all foreign keys and frequent query filters; add composite indexes for game history (`(white_user_id, completed_at DESC)`, `(black_user_id, completed_at DESC)`).
- Partition `game_moves` and `game_events` when scale justifies it.
- Wrap game completion + rating updates in PostgreSQL transactions.
- Enforce unique constraints for idempotency (`payment_webhook_events`, `game_moves`, `game_events`).
- Never store plaintext passwords or raw payment card details; apply soft deletion (`deleted_at`) and data retention policies.

---

## 9. PHASED IMPLEMENTATION ROADMAP

1. **Phase 1 — Production Core (Current → Hardened MVP):**
   - Refactor `playchessonline_app` to **Feature-First Clean Architecture** (`core/` + `features/<name>/{domain,data,presentation}/`) with `flutter_riverpod` & `go_router` across Android, iOS, Web, and macOS.
   - Replace `playchessonline_server/src/store/db.js` JSON fallback with full PostgreSQL schema + migrations (`pg`).
   - Add `zod` validation, refresh tokens, and Redis + `@socket.io/redis-adapter`.
   - Upgrade Elo to per-time-control Glicko-2.
2. **Phase 2 — Stockfish + AI Coaching:**
   - Integrate Stockfish UCI worker pool via BullMQ in `playchessonline_server`.
   - Implement `REVIEW-01`..`REVIEW-04` in Flutter (`playchessonline_app`).
   - Add LLM explanation service with `chess.js` move verification and caching.
3. **Phase 3 — Learning, Puzzles & Social:**
   - Add Puzzle Rush (`PUZZLE-03`), Puzzle Battle (`PUZZLE-04`), Courses/Lessons (`LEARN-01`..`LEARN-05`), Opening Explorer, and Insights.
   - Add Friends, Messaging, Clubs, and Tournaments.
   - Expand `playchessonline_admin` (React.js) for Content, Tournament, and Moderation workflows.
4. **Phase 4 — Monetization, Anti-Cheat & Scale:**
   - Add Subscriptions & Billing webhooks, anti-cheat engine correlation pipeline, and OpenTelemetry/Sentry observability on manually managed Node.js/Nginx/PostgreSQL/Redis hosts.

