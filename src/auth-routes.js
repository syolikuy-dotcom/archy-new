import crypto from 'node:crypto';
import { Router } from 'express';
import {
  config,
  googleOAuthEnabled,
  createUserToken,
  verifyUserToken,
  createOAuthState,
  verifyOAuthState
} from './config.js';
import { asyncHandler, strictAuthRateLimit, adminRateLimit, requireAdminAuth, noStore } from './middleware.js';
import { HttpError } from './lib/http.js';
import {
  upsertUserProfile,
  updateUserProfile,
  deleteUserAccount,
  getUserById,
  isUsernameAvailable,
  getPublicUserProfile,
  updateUserLibrary,
  getUserStats,
  createPcSyncPair,
  getPcSyncPair,
  completePcSyncPair
} from './lib/user-store.js';

const SAFE_HOST_HEADER_RE = /^(?:\[[a-fA-F0-9:]+\]|[a-zA-Z0-9.-]{1,253})(?::\d{1,5})?$/;

export function resolveBaseUrl(req) {
  if (config.publicBaseUrl) {
    try {
      const parsed = new URL(config.publicBaseUrl);
      if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
        return parsed.origin;
      }
    } catch {
      // Fall back to verified request headers
    }
  }

  let cfScheme = '';
  const cfVisitor = req.get('cf-visitor');
  if (cfVisitor && typeof cfVisitor === 'string') {
    try {
      const parsedCf = JSON.parse(cfVisitor);
      if (parsedCf && (parsedCf.scheme === 'https' || parsedCf.scheme === 'http')) {
        cfScheme = parsedCf.scheme;
      }
    } catch {}
  }

  let stdForwardedHost = '';
  let stdForwardedProto = '';
  const forwardedHeader = req.get('forwarded');
  if (forwardedHeader && typeof forwardedHeader === 'string') {
    const firstHop = forwardedHeader.split(',')[0] || '';
    const hostMatch = firstHop.match(/host="?([^";\s]+)"?/i);
    const protoMatch = firstHop.match(/proto="?([^";\s]+)"?/i);
    if (hostMatch) stdForwardedHost = hostMatch[1].trim();
    if (protoMatch) stdForwardedProto = protoMatch[1].trim().toLowerCase();
  }

  const forwardedProto = (
    req.get('x-forwarded-proto')?.split(',')[0]?.trim()?.toLowerCase()
    || cfScheme
    || stdForwardedProto
  );
  const candidateHost = String(
    req.get('x-forwarded-host')?.split(',')[0]?.trim()
    || stdForwardedHost
    || req.get('host')
    || 'localhost:3000'
  ).trim();
  let host = SAFE_HOST_HEADER_RE.test(candidateHost) ? candidateHost : 'localhost:3000';
  let proto = forwardedProto
    ? (forwardedProto === 'http' ? 'http' : 'https')
    : (req.secure || req.protocol === 'https' ? 'https' : 'http');

  const isLocalHost = /^(?:localhost|127\.0\.0\.1|\[::1\])(?::\d+)?$/i.test(host);
  if (isLocalHost) {
    const originHeader = req.get('origin') || '';
    if (originHeader) {
      try {
        const parsedOrigin = new URL(originHeader);
        if (
          (parsedOrigin.protocol === 'http:' || parsedOrigin.protocol === 'https:')
          && SAFE_HOST_HEADER_RE.test(parsedOrigin.host)
        ) {
          host = parsedOrigin.host;
          proto = parsedOrigin.protocol === 'https:' ? 'https' : 'http';
        }
      } catch {}
    }
  }
  return `${proto}://${host}`;
}

function escapeHtml(text) {
  return String(text || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function extractRawUserToken(req) {
  return req.get('x-user-token')
    || (req.get('authorization')?.startsWith('Bearer ') ? req.get('authorization').slice(7).trim() : null)
    || null;
}

export function optionalUserAuth(req) {
  const raw = extractRawUserToken(req);
  if (!raw) return null;
  const claims = verifyUserToken(raw);
  return claims && claims.sub ? claims : null;
}

export function requireUserAuth(req) {
  const claims = optionalUserAuth(req);
  if (!claims) {
    throw new HttpError('valid user session token required', 401);
  }
  return claims;
}

function serializePrivateUser(user) {
  return {
    id: user.id,
    name: user.name || 'Archys Listener',
    username: user.username || '',
    email: user.email || '',
    picture: user.picture || '',
    showStatsInProfile: user.showStatsInProfile !== false,
    createdAt: user.createdAt || null,
    lastLoginAt: user.lastLoginAt || null
  };
}

const router = Router();
router.use(noStore);

router.get('/auth/status', strictAuthRateLimit, (req, res) => {
  const baseUrl = resolveBaseUrl(req);
  res.json({
    success: true,
    googleOAuthConfigured: googleOAuthEnabled(),
    callbackUrl: `${baseUrl}/api/auth/google/callback`,
    deepLinkScheme: 'archys://auth'
  });
});

router.get('/auth/google/start', strictAuthRateLimit, (req, res) => {
  if (!googleOAuthEnabled()) {
    return res.status(503).json({
      success: false,
      error: 'sign-in currently unavailable'
    });
  }

  const platform = req.query.platform === 'web' ? 'web' : 'flutter';
  const baseUrl = resolveBaseUrl(req);
  const redirectUri = `${baseUrl}/api/auth/google/callback`;
  const state = createOAuthState({ platform });

  const params = new URLSearchParams({
    client_id: config.googleClientId,
    redirect_uri: redirectUri,
    response_type: 'code',
    scope: 'openid email profile',
    access_type: 'online',
    prompt: 'select_account',
    state
  });

  res.redirect(`https://accounts.google.com/o/oauth2/v2/auth?${params.toString()}`);
});

router.get(['/auth/google/callback', '/auth/google/callback/'], asyncHandler(async (req, res) => {
  const { code, state, error: oauthErr } = req.query;
  const parsedState = verifyOAuthState(String(state || ''));
  if (!parsedState) {
    return res.status(400).send('<h2>Invalid or expired login state. Please try again from Archys.</h2>');
  }

  const platform = parsedState.platform === 'web' ? 'web' : 'flutter';
  if (oauthErr) {
    if (platform === 'flutter') {
      return res.redirect(`archys://auth?error=${encodeURIComponent(String(oauthErr))}`);
    }
    return res.status(400).send(`<h2>Google sign-in cancelled: ${escapeHtml(oauthErr)}</h2>`);
  }

  if (!code || !googleOAuthEnabled()) {
    return res.status(400).send('<h2>Missing authorization code or server OAuth configuration.</h2>');
  }

  const baseUrl = resolveBaseUrl(req);
  const redirectUri = `${baseUrl}/api/auth/google/callback`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      code: String(code),
      client_id: config.googleClientId,
      client_secret: config.googleClientSecret,
      redirect_uri: redirectUri,
      grant_type: 'authorization_code'
    })
  });

  const tokenJson = await tokenRes.json().catch(() => ({}));
  if (!tokenRes.ok || !tokenJson.access_token) {
    const msg = tokenJson.error_description || tokenJson.error || 'token exchange failed';
    if (platform === 'flutter') {
      return res.redirect(`archys://auth?error=${encodeURIComponent(msg)}`);
    }
    return res.status(400).send(`<h2>Login failed: ${escapeHtml(msg)}</h2>`);
  }

  const userRes = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
    headers: { Authorization: `Bearer ${tokenJson.access_token}` }
  });
  const profile = await userRes.json().catch(() => ({}));
  if (!userRes.ok || !profile.sub) {
    return res.status(502).send('<h2>Failed to retrieve Google account profile.</h2>');
  }

  const user = upsertUserProfile({
    id: `google:${profile.sub}`,
    email: profile.email || '',
    name: profile.name || profile.given_name || 'Google User',
    picture: profile.picture || ''
  });
  const sessionToken = createUserToken(user);

  if (platform === 'flutter') {
    const qs = new URLSearchParams({
      token: sessionToken,
      name: user.name,
      email: user.email,
      picture: user.picture && !user.picture.startsWith('data:') ? user.picture : '',
      username: user.username || '',
      createdAt: user.createdAt || '',
      showStatsInProfile: String(user.showStatsInProfile !== false)
    });
    const deepLink = `archys://auth?${qs.toString()}`;
    return res.send(`<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Signed in to Archys</title>
  <style>
    body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;background:#08090C;color:#fff;font-family:-apple-system,BlinkMacSystemFont,sans-serif;text-align:center;padding:24px;}
    .card{max-width:360px;background:#11141B;border:1px solid rgba(255,255,255,0.12);border-radius:22px;padding:28px;}
    .btn{display:inline-block;margin-top:18px;padding:12px 24px;border-radius:999px;background:#FFFFFF;color:#08090C;font-weight:700;text-decoration:none;}
    p{color:#b3c2d6;font-size:14px;line-height:1.5;}
  </style>
</head>
<body>
  <div class="card">
    <h2>Welcome, ${escapeHtml(user.name)}</h2>
    <p>Returning to Archys app...</p>
    <a class="btn" href="${escapeHtml(deepLink)}">Open Archys</a>
  </div>
  <script>window.location.replace(${JSON.stringify(deepLink)});</script>
</body>
</html>`);
  }

  const webUser = JSON.stringify({
    token: sessionToken,
    user: serializePrivateUser(user)
  });
  const targetOrigin = JSON.stringify(baseUrl);
  return res.send(`<!DOCTYPE html><html><body style="background:#08090C;color:#fff;font-family:-apple-system,sans-serif;text-align:center;padding:40px"><script>
    if (window.opener) {
      window.opener.postMessage({ type: 'LUNARELLYS_AUTH_SUCCESS', payload: ${webUser} }, ${targetOrigin});
      window.close();
    } else {
      window.location.href = '/';
    }
  </script><p>Signed in as ${escapeHtml(user.name)}. You can close this window.</p></body></html>`);
}));

function sanitizeYtmPicture(raw) {
  const val = String(raw || '').trim();
  if (!val || val.length > 500) return '';
  try {
    const parsed = new URL(val);
    if (parsed.protocol !== 'https:') return '';
    const host = parsed.hostname.toLowerCase();
    const allowed = ['lh3.googleusercontent.com', 'yt3.ggpht.com', 'yt3.googleusercontent.com', 'avatars.githubusercontent.com'];
    if (!allowed.some((h) => host === h || host.endsWith(`.${h}`))) return '';
    return parsed.toString();
  } catch {
    return '';
  }
}

router.post('/auth/ytm-session', strictAuthRateLimit, (req, res) => {
  const body = req.body;
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new HttpError('valid JSON session payload required', 400);
  }

  const rawEmail = String(body.email || '').trim().slice(0, 160);
  const rawName = String(body.name || '').trim().replace(/[\r\n\t]+/g, ' ').slice(0, 80);
  const rawAccountKey = String(body.accountKey || '').trim().slice(0, 200);
  const picture = sanitizeYtmPicture(body.picture);

  const normalizedEmail = rawEmail && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(rawEmail)
    ? rawEmail.toLowerCase()
    : '';

  const seed = normalizedEmail || rawAccountKey || crypto.randomBytes(16).toString('hex');
  const hash = crypto.createHash('sha256').update(`ytm:${seed}`).digest('hex').slice(0, 24);
  const userId = `ytm:${hash}`;

  const fallbackName = normalizedEmail
    ? normalizedEmail.split('@')[0]
    : 'YouTube Music';

  const user = upsertUserProfile({
    id: userId,
    email: normalizedEmail || 'YouTube Music Terhubung',
    name: rawName || fallbackName,
    picture
  });
  const token = createUserToken(user);

  res.json({
    success: true,
    token,
    user: serializePrivateUser(user)
  });
});

router.get('/auth/me', (req, res) => {
  const claims = requireUserAuth(req);
  const user = getUserById(claims.sub) || {
    id: claims.sub,
    email: claims.email,
    name: claims.name,
    username: '',
    picture: '',
    showStatsInProfile: true,
    createdAt: null
  };
  res.json({
    success: true,
    user: serializePrivateUser(user)
  });
});

router.get('/user/username-check', (req, res) => {
  const claims = optionalUserAuth(req);
  const candidate = String(req.query.u || req.query.username || '').trim();
  const result = isUsernameAvailable(candidate, claims?.sub || null);
  res.json({
    success: true,
    ...result
  });
});

router.patch('/user/profile', (req, res) => {
  const claims = requireUserAuth(req);
  if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body)) {
    throw new HttpError('valid JSON profile payload required', 400);
  }
  let user = getUserById(claims.sub);
  if (!user) {
    user = upsertUserProfile({
      id: claims.sub,
      email: claims.email,
      name: claims.name,
      picture: ''
    });
  }
  try {
    const updated = updateUserProfile(claims.sub, {
      name: req.body.name,
      username: req.body.username,
      picture: req.body.picture,
      showStatsInProfile: req.body.showStatsInProfile
    });
    res.json({
      success: true,
      user: serializePrivateUser(updated)
    });
  } catch (err) {
    throw new HttpError(err.message || 'Gagal memperbarui profil', 400);
  }
});

router.delete('/user/account', (req, res) => {
  const claims = requireUserAuth(req);
  deleteUserAccount(claims.sub);
  res.json({ success: true });
});

router.get('/user/public/:identifier', (req, res) => {
  const identifier = String(req.params.identifier || '').trim();
  if (!identifier) {
    throw new HttpError('identifier required', 400);
  }
  const profile = getPublicUserProfile(identifier);
  if (!profile) {
    throw new HttpError('Profil publik tidak ditemukan', 404);
  }
  res.json({
    success: true,
    profile
  });
});

router.post('/sync/pc-pair', (req, res) => {
  const claims = requireUserAuth(req);
  const pair = createPcSyncPair(claims.sub);
  res.json({
    success: true,
    ...pair
  });
});

router.post('/sync/pc-pair/claim', (req, res) => {
  const claims = requireUserAuth(req);
  const code = String(req.body?.code || '').trim().toUpperCase();
  if (!code) {
    throw new HttpError('Kode QR PC wajib diisi', 400);
  }
  const user = getUserById(claims.sub) || {
    id: claims.sub,
    name: claims.name,
    username: '',
    picture: ''
  };
  const updated = completePcSyncPair(code, user);
  if (!updated) {
    throw new HttpError('Kode QR sinkron tidak ditemukan atau kedaluwarsa', 404);
  }
  res.json({
    success: true,
    ...updated
  });
});

router.get('/sync/pc-pair/:code', (req, res) => {
  const code = String(req.params.code || '').trim().toUpperCase();
  const pair = getPcSyncPair(code);
  if (!pair) {
    throw new HttpError('Kode QR sinkron tidak ditemukan atau kedaluwarsa', 404);
  }
  res.json({
    success: true,
    ...pair
  });
});

router.get('/user/sync', (req, res) => {
  const claims = requireUserAuth(req);
  const user = getUserById(claims.sub);
  res.json({
    success: true,
    library: user?.library || {
      likedSongs: [],
      playlists: [],
      followedArtists: [],
      savedAlbums: [],
      savedPlaylists: [],
      pinnedSpeedDial: [],
      recentlyPlayed: [],
      playCounts: {},
      streakData: null,
      updatedAt: null
    }
  });
});

router.put('/user/sync', (req, res) => {
  const claims = requireUserAuth(req);
  if (!req.body || typeof req.body !== 'object' || Array.isArray(req.body)) {
    throw new HttpError('valid JSON library object required', 400);
  }
  let user = getUserById(claims.sub);
  if (!user) {
    user = upsertUserProfile({
      id: claims.sub,
      email: claims.email,
      name: claims.name,
      picture: ''
    });
  }
  const library = updateUserLibrary(claims.sub, req.body);
  res.json({ success: true, library });
});

router.post('/admin/verify', adminRateLimit, requireAdminAuth, (req, res) => {
  res.json({ success: true, admin: true });
});

router.get('/admin/stats', adminRateLimit, requireAdminAuth, (req, res) => {
  const baseUrl = resolveBaseUrl(req);
  res.json({
    success: true,
    uptime: Math.floor(process.uptime()),
    memoryMb: Number((process.memoryUsage().heapUsed / 1048576).toFixed(1)),
    node: process.version,
    googleOAuthConfigured: googleOAuthEnabled(),
    callbackUrl: `${baseUrl}/api/auth/google/callback`,
    users: getUserStats()
  });
});

export default router;

