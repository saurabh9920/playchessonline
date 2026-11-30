# PlayChessOnline (Chess.com Clone)

A full-stack Chess.com clone built with:
- **`playchessonline_server`**: Node.js + Express + Socket.IO + `chess.js` backend (real-time matchmaking, friend challenge codes, live clocks, Elo ratings, 5 AI bots, tactical puzzles, and full-game PGN/FEN analysis).
- **`playchessonline_admin`**: Next.js 15 + TypeScript + Tailwind CSS admin dashboard (overview metrics, player & Elo management, ban/unban, live game monitor & termination, puzzle CRUD, moderation reports).
- **`playchessonline_app`**: Flutter cross-platform app (Mobile, Web, Desktop) using MVVM + Repository architecture.

## Documentation
- [Detailed Engineering PRD & Implementation Blueprint (v2.1)](./docs/PRD.md)

## Quick Start

### 1. Start the Node.js Backend (`http://localhost:4000`)
```bash
cd playchessonline_server
npm install
npm run dev
```

Seeded accounts:
- **Admin**: `admin` / `admin123`
- **Player**: `ChessLearner` / `chess123`

### 2. Start the Next.js Admin Dashboard (`http://localhost:3001`)
```bash
cd playchessonline_admin
npm install
npm run dev
```

### 3. Run the Flutter App
```bash
cd playchessonline_app
flutter create . --platforms=ios,android,web,macos
flutter pub get
flutter run
```

