# Manual Deployment Runbook (No Docker)

## 1. Host Prerequisites
- **Node.js 20+**, **PM2** (`npm i -g pm2`), **Nginx**
- **PostgreSQL 15+** (`DATABASE_URL` configured in `playchessonline_server/.env`)
- **Redis 7+** (optional for single-node, required for multi-instance Socket.IO & BullMQ)
- **Stockfish** (`apt install stockfish` or `brew install stockfish`; set `STOCKFISH_PATH` if non-standard)

## 2. Node.js Backend (`playchessonline_server`)
```bash
cd playchessonline_server
npm ci --omit=dev
# Ensure .env contains PORT, JWT_SECRET, DATABASE_URL, STOCKFISH_PATH
npm run seed:admin
npm run seed:puzzles
pm2 start ../deploy/ecosystem.config.cjs
pm2 save
```

## 3. React Admin Portal (`playchessonline_admin`)
```bash
cd playchessonline_admin
npm ci
npm run build
pm2 start npm --name playchessonline-admin -- run start
```

## 4. Flutter Multi-Platform Builds (`playchessonline_app`)
```bash
cd playchessonline_app
flutter pub get
flutter build web --release       # Copy build/web/* to /var/www/playchessonline_web
flutter build apk --release       # Android
flutter build appbundle --release # Google Play
flutter build ipa --release       # iOS
flutter build macos --release     # macOS
```

## 5. Nginx & TLS
```bash
sudo cp deploy/nginx.conf /etc/nginx/sites-available/playchessonline
sudo ln -sf /etc/nginx/sites-available/playchessonline /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d playchessonline.example.com
```

