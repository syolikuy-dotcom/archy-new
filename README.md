# Archys Music Platform

Full-stack **Archys** platform — Node.js 20+ (ESM) + Express backend for **Admin Monitoring**, **APK Update Notifications**, **Listen Together**, and **Google Cloud Sync**, paired with a Flutter Android/Desktop client that streams music/lyrics directly on-device, developed by **wtf.w4n_**.

## Quick Setup for Pterodactyl / VPS / Docker

1. Clone or upload this repository to your Pterodactyl Node.js Egg (Node.js 20 or 22 recommended).
2. Set Startup Command:
   ```bash
   npm install --omit=dev && npm start
   ```
3. Configure Environment Variables:
   - `PORT` or `SERVER_PORT`: Automatically mapped by Pterodactyl Allocation (e.g. `25772`).
   - `PUBLIC_BASE_URL`: Set to your node URL, e.g. `http://de1.bot-hosting.cloud:25772`.
   - `API_KEYS`: Leave empty or set comma-separated keys compiled into the Flutter APK via `--dart-define=API_KEY=...`.
   - `ADMIN_PASSCODE`: Required to unlock `/dashboard`, `/api/admin/overview`, `/api/admin/app-update`, & `/docs`.
   - `PUBLIC_DOCS`: Set `true` to make `/docs` accessible without admin passcode.
   - `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET`: Optional Google OAuth 2.0 credentials for synced playlists/likes. Authorized redirect URI: `<PUBLIC_BASE_URL>/api/auth/google/callback`.

## Key Endpoints

- `GET /` & `GET /dashboard` — **Archys Admin Monitoring & APK Update Console** (`dashboard.html`)
- `GET /docs` — **Interactive API Documentation & Tester**
- `GET /api/app/update` — **APK Update Check & Live Announcement Feed**
- `POST /api/app/heartbeat` — **Anonymous APK Telemetry Heartbeat**
- `GET /api/admin/overview` & `POST|PUT|DELETE /api/admin/app-update` — **Admin Stats & Update Publisher**
- `POST /api/listen-together/*` — **Synced Listen Together Rooms**
- `GET /api/auth/*` & `GET|PUT /api/user/sync` — **Google OAuth & Cloud Library Sync**

## Building the Flutter App

Compile the backend URL & optional API key directly at build time (no client-side server editor or admin gate in APK):

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=http://de1.bot-hosting.cloud:25772 \
  --dart-define=API_KEY=your_optional_key
```
