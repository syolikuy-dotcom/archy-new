import { Router } from 'express';
import fs from 'node:fs';
import path from 'node:path';
import { Readable } from 'node:stream';
import { randomBytes, createHash, timingSafeEqual as cryptoTimingSafeEqual } from 'node:crypto';
import { config, authEnabled, googleOAuthEnabled, adminConfigured } from './config.js';
import { TtlCache } from './lib/cache.js';
import { asyncHandler, downloadRateLimit, requireAdminAuth, adminRateLimit, noStore } from './middleware.js';
import { routes } from './routes-registry.js';
import * as searchScraper from './scrapers/search.js';
import * as ytScraper from './scrapers/youtube.js';
import * as musicScraper from './scrapers/music.js';
import { downloadV1 } from './scrapers/downloader-v1.js';
import { downloadV2 } from './scrapers/downloader-v2.js';
import { downloadV3 } from './scrapers/downloader-v3.js';
import { HttpError, UpstreamError, extractVideoId } from './lib/http.js';
import { getAdminUserSummary, getUserStats, getUserById, normalizeUsername } from './lib/user-store.js';
import {
  getAppUpdateConfig,
  setAppUpdateConfig,
  resetAppUpdateConfig,
  recordClientHeartbeat,
  getClientStats
} from './lib/app-update-store.js';
import {
  addSseClient,
  publishNotification,
  listNotifications,
  deleteNotification,
  getSseClientCount
} from './lib/notification-store.js';
import authRouter, { resolveBaseUrl, optionalUserAuth, requireUserAuth } from './auth-routes.js';

const cache = new TtlCache(config.cacheMaxEntries);
const TTL = config.cacheTtlMs;

const inFlight = new Map();

function cachedFn(keyFn, resolver, ttl = TTL) {
  return async (...args) => {
    const key = keyFn(...args);
    const hit = cache.get(key);
    if (hit !== undefined) return hit;
    if (inFlight.has(key)) return inFlight.get(key);
    const promise = Promise.resolve()
      .then(() => resolver(...args))
      .then((value) => {
        cache.set(key, value, ttl);
        return value;
      })
      .finally(() => {
        inFlight.delete(key);
      });
    inFlight.set(key, promise);
    return promise;
  };
}

const cachedSearch = cachedFn((q, gl, hl) => `search|all|${q}|${gl}|${hl}`, (q, gl, hl) => searchScraper.searchAll(q, { gl, hl }));
const cachedSearchType = cachedFn((t, q, gl, hl) => `search|${t}|${q}|${gl}|${hl}`, (t, q, gl, hl) => searchScraper.searchAll(q, { type: t, gl, hl }));
const cachedShorts = cachedFn((q, gl, hl) => `search|shorts|${q}|${gl}|${hl}`, (q, gl, hl) => searchScraper.searchShorts(q, { gl, hl }));
const cachedVideo = cachedFn((id) => `video|${id}`, (id) => ytScraper.getVideoMeta(id));
const cachedComments = cachedFn((id, cont) => `comments|${id}|${cont || ''}`, (id, cont) => ytScraper.getComments(id, cont), 120000);
const cachedChannel = cachedFn((id) => `channel|${id}`, (id) => ytScraper.getChannelMeta(id));
const cachedChannelVideos = cachedFn((id, tab) => `channelvideos|${id}|${tab}`, (id, tab) => ytScraper.getChannelVideos(id, tab));
const cachedTrending = cachedFn((region) => `trending|${region}`, (region) => ytScraper.getTrending(region));
const cachedPlaylist = cachedFn((id) => `playlist|${id}`, (id) => ytScraper.getPlaylistMeta(id));

const cachedMusicSearch = cachedFn((q, f, token) => `msearch|${q}|${f}|${token || ''}`, (q, f, token) => musicScraper.musicSearch(q, f, 1, token), 180000);
const cachedMusicSuggestions = cachedFn((q) => `msugg|${q}`, (q) => musicScraper.musicSuggestions(q), 300000);
const cachedMusicArtist = cachedFn((id) => `martist|${id}`, (id) => musicScraper.musicArtist(id));
const cachedMusicAlbum = cachedFn((id, token) => `malbum|${id}|${token || ''}`, (id, token) => musicScraper.musicAlbum(id, 1, token));
const cachedMusicPlaylist = cachedFn((id, token) => `mplaylist|${id}|${token || ''}`, (id, token) => musicScraper.musicPlaylist(id, 1, token));
const cachedMusicHome = cachedFn(() => 'mhome', () => musicScraper.musicHome());
const cachedMusicExplore = cachedFn(() => 'mexplore', () => musicScraper.musicExplore());
const cachedMusicCharts = cachedFn(() => 'mcharts', () => musicScraper.musicCharts());
const cachedMusicMoods = cachedFn(() => 'mmoods', () => musicScraper.musicMoods());
const cachedMusicMood = cachedFn((b, p) => `mmood|${b}|${p}`, (b, p) => musicScraper.musicMoodPlaylists(b, p));
const cachedMusicSong = cachedFn((id, ly) => `msong|${id}|${ly}`, (id, ly) => musicScraper.musicSong(id, ly));
const cachedMusicStream = cachedFn((id) => `mstream|${id}`, (id) => musicScraper.musicStream(id), 60 * 60 * 1000);
const cachedMusicLyrics = cachedFn((id, t, a, d) => `mlyrics|${id}|${t}|${a}|${d}`, (id, t, a, d) => musicScraper.getSyncedLyrics(id, { title: t, artist: a, durationSeconds: d }), 30 * 60 * 1000);
const cachedMusicRadio = cachedFn((id) => `mradio|${id}`, (id) => musicScraper.getRadioQueue(id), 10 * 60 * 1000);

function requireQuery(value, name) {
  if (!value || !String(value).trim()) {
    throw new HttpError(`missing required query parameter '${name}'`, 400);
  }
  return String(value).trim();
}

function parseBool(value, fallback = true) {
  if (value === undefined || value === null) return fallback;
  return !['false', '0', 'no'].includes(String(value).toLowerCase());
}

const router = Router();
router.use(authRouter);

router.get('/', (req, res) => {
  res.json({
    success: true,
    name: `${config.serviceName} REST API`,
    service: 'archys-api',
    version: config.appVersion,
    developer: config.developer,
    auth: authEnabled() ? 'API key required' : 'open',
    region: config.defaultRegion
  });
});

router.get('/admin/routes', noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  res.json({
    success: true,
    cache: cache.stats(),
    endpoints: routes.map((r) => ({ method: r.method, path: r.path, description: r.description }))
  });
});

router.get('/health', (req, res) => {
  res.json({
    success: true,
    status: 'ok',
    service: config.serviceName,
    version: config.appVersion,
    developer: config.developer,
    uptime: Math.floor(process.uptime()),
    region: config.defaultRegion,
    authRequired: authEnabled(),
    googleOAuthConfigured: googleOAuthEnabled(),
    cache: cache.stats()
  });
});

router.get(['/node/info', '/node/info/'], (req, res) => {
  const baseUrl = resolveBaseUrl(req);
  res.json({
    success: true,
    status: 'online',
    service: config.serviceName,
    version: config.appVersion,
    developer: config.developer,
    region: config.defaultRegion,
    baseUrl,
    authRequired: authEnabled(),
    googleOAuthConfigured: googleOAuthEnabled(),
    adminConfigured: adminConfigured(),
    callbackUrl: `${baseUrl}/api/auth/google/callback`,
    publicDocs: config.publicDocs,
    uptime: Math.floor(process.uptime())
  });
});

router.get(['/app/update', '/app/update/'], noStore, (req, res) => {
  res.json({
    success: true,
    ...getAppUpdateConfig()
  });
});

router.post(['/app/heartbeat', '/app/heartbeat/'], noStore, (req, res) => {
  const body = req.body && typeof req.body === 'object' && !Array.isArray(req.body) ? req.body : {};
  const recorded = recordClientHeartbeat(body);
  res.json({
    success: true,
    recorded
  });
});

router.get(['/admin/overview', '/admin/overview/'], noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  cleanupListenRooms();
  const mem = process.memoryUsage();
  const userStats = getUserStats();
  const recentUsers = getAdminUserSummary(50);
  const clients = getClientStats();
  const rooms = Array.from(listenRooms.values())
    .sort((a, b) => b.updatedAt - a.updatedAt)
    .map((room) => ({
      roomCode: room.roomCode,
      hostName: room.hostName,
      memberCount: Array.isArray(room.members) ? room.members.length : 0,
      members: Array.isArray(room.members) ? room.members.slice(0, 25) : [],
      trackTitle: room.track?.title || null,
      trackArtist: room.track?.artist || (room.track?.artists?.[0]?.name ?? null),
      isPlaying: Boolean(room.isPlaying),
      positionMs: room.positionMs || 0,
      updatedAt: room.updatedAt
    }));

  res.json({
    success: true,
    server: {
      status: 'ok',
      service: config.serviceName,
      version: config.appVersion,
      developer: config.developer,
      uptimeSeconds: Math.floor(process.uptime()),
      memoryMb: Number((mem.heapUsed / 1048576).toFixed(1)),
      heapTotalMb: Number((mem.heapTotal / 1048576).toFixed(1)),
      rssMb: Number((mem.rss / 1048576).toFixed(1)),
      nodeVersion: process.version,
      platform: process.platform,
      region: config.defaultRegion,
      authRequired: authEnabled(),
      googleOAuthConfigured: googleOAuthEnabled(),
      adminConfigured: adminConfigured(),
      publicBaseUrl: resolveBaseUrl(req),
      cache: cache.stats()
    },
    users: {
      totalUsers: userStats.totalUsers,
      recentUsers
    },
    clients,
    listenTogether: {
      activeRooms: rooms.length,
      rooms
    },
    appUpdate: getAppUpdateConfig(),
    notifications: listNotifications({ limit: 30 }),
    sseClients: getSseClientCount()
  });
});

function handleSaveAppUpdate(req, res) {
  let saved;
  try {
    saved = setAppUpdateConfig(req.body || {});
  } catch (err) {
    throw new HttpError(err.message || 'invalid app update payload', 400);
  }

  let notification = null;
  const shouldNotify = Boolean(
    req.body?.sendPush !== false
    && (saved.apkUrl || saved.message || (saved.announcementEnabled && (saved.announcementTitle || saved.announcementMessage)))
  );
  if (shouldNotify) {
    try {
      const isAnnOnly = !saved.apkUrl && !saved.message && saved.announcementEnabled;
      notification = publishNotification({
        type: isAnnOnly ? 'announcement' : 'update',
        title: isAnnOnly
          ? (saved.announcementTitle || saved.title || 'Pengumuman Archys')
          : (saved.title || `Pembaruan tersedia v${saved.latestVersion}`),
        body: isAnnOnly
          ? (saved.announcementMessage || '')
          : (saved.message || `Archys v${saved.latestVersion} (Build ${saved.latestBuildCode}) siap diunduh.`),
        version: saved.latestVersion,
        buildCode: saved.latestBuildCode,
        apkUrl: saved.apkUrl || '',
        meta: { forceUpdate: Boolean(saved.forceUpdate) }
      });
    } catch {
      notification = null;
    }
  }

  res.json({
    success: true,
    ...saved,
    notification
  });
}

router.post(['/admin/app-update', '/admin/app-update/'], noStore, adminRateLimit, requireAdminAuth, handleSaveAppUpdate);
router.put(['/admin/app-update', '/admin/app-update/'], noStore, adminRateLimit, requireAdminAuth, handleSaveAppUpdate);
router.delete(['/admin/app-update', '/admin/app-update/'], noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  const saved = resetAppUpdateConfig();
  res.json({
    success: true,
    ...saved
  });
});

router.get(['/notifications', '/notifications/'], noStore, (req, res) => {
  const sinceMs = Number(req.query.sinceMs || 0);
  const limit = Number(req.query.limit || 30);
  res.json({
    success: true,
    serverTimeMs: Date.now(),
    notifications: listNotifications({ sinceMs, limit })
  });
});

router.get(['/notifications/stream', '/notifications/stream/'], noStore, (req, res) => {
  res.status(200);
  res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
  res.setHeader('Cache-Control', 'no-cache, no-transform');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  if (typeof res.flushHeaders === 'function') {
    res.flushHeaders();
  }
  const initPayload = {
    serverTimeMs: Date.now(),
    notifications: listNotifications({ limit: 15 })
  };
  res.write(`event: init\ndata: ${JSON.stringify(initPayload)}\n\n`);
  addSseClient(res);
});

router.get(['/admin/notifications', '/admin/notifications/'], noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  res.json({
    success: true,
    sseClients: getSseClientCount(),
    notifications: listNotifications({ limit: 50 })
  });
});

router.post(['/admin/notifications', '/admin/notifications/'], noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  const body = req.body && typeof req.body === 'object' && !Array.isArray(req.body) ? req.body : {};
  let notification;
  try {
    notification = publishNotification({
      type: body.type || 'announcement',
      title: body.title,
      body: body.body || '',
      version: body.version || '',
      buildCode: body.buildCode || null,
      apkUrl: body.apkUrl || '',
      roomCode: body.roomCode || '',
      meta: body.meta || null
    });
  } catch (err) {
    throw new HttpError(err.message || 'invalid notification payload', 400);
  }
  res.json({
    success: true,
    notification
  });
});

router.delete('/admin/notifications/:id', noStore, adminRateLimit, requireAdminAuth, (req, res) => {
  const removed = deleteNotification(req.params.id);
  if (!removed) {
    throw new HttpError('notification not found', 404);
  }
  res.json({ success: true });
});

router.get('/search', asyncHandler(async (req, res) => {
  const q = requireQuery(req.query.q || req.query.query, 'q');
  const gl = req.query.gl ? String(req.query.gl).slice(0, 2) : config.defaultRegion;
  const hl = req.query.hl ? String(req.query.hl).slice(0, 5) : 'en';
  const data = await cachedSearch(q, gl, hl);
  res.json({ success: true, ...data });
}));

for (const type of ['video', 'channel', 'playlist']) {
  router.get(`/search/${type}`, asyncHandler(async (req, res) => {
    const q = requireQuery(req.query.q || req.query.query, 'q');
    const gl = req.query.gl ? String(req.query.gl).slice(0, 2) : config.defaultRegion;
    const hl = req.query.hl ? String(req.query.hl).slice(0, 5) : 'en';
    const data = await cachedSearchType(type, q, gl, hl);
    res.json({ success: true, ...data });
  }));
}

router.get('/search/shorts', asyncHandler(async (req, res) => {
  const q = requireQuery(req.query.q || req.query.query, 'q');
  const gl = req.query.gl ? String(req.query.gl).slice(0, 2) : config.defaultRegion;
  const hl = req.query.hl ? String(req.query.hl).slice(0, 5) : 'en';
  const data = await cachedShorts(q, gl, hl);
  res.json({ success: true, ...data });
}));

router.get('/video', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const video = await cachedVideo(id);
  res.json({ success: true, video });
}));

router.get('/video/comments', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const continuation = req.query.continuation ? String(req.query.continuation) : null;
  const data = await cachedComments(id, continuation);
  res.json({ success: true, ...data });
}));

router.get('/channel', asyncHandler(async (req, res) => {
  const id = requireQuery(req.query.id, 'id');
  const channel = await cachedChannel(id);
  res.json({ success: true, channel });
}));

router.get('/channel/videos', asyncHandler(async (req, res) => {
  const id = requireQuery(req.query.id, 'id');
  const tab = ['videos', 'shorts', 'streams'].includes(req.query.tab) ? req.query.tab : 'videos';
  const data = await cachedChannelVideos(id, tab);
  res.json({ success: true, ...data });
}));

router.get('/trending', asyncHandler(async (req, res) => {
  const region = req.query.region ? String(req.query.region).slice(0, 2).toUpperCase() : config.defaultRegion;
  const data = await cachedTrending(region);
  res.json({ success: true, ...data });
}));

router.get('/playlist', asyncHandler(async (req, res) => {
  const raw = requireQuery(req.query.id || req.query.list, 'id');
  const id = raw.match(/(PL|OL|UU|FL|LL|RD)[\w-]{10,}/)?.[0] || raw;
  const playlist = await cachedPlaylist(id);
  res.json({ success: true, playlist });
}));

const MUSIC_FILTERS = ['all', 'songs', 'videos', 'albums', 'artists', 'playlists', 'community_playlists', 'featured_playlists', 'podcasts', 'episodes', 'profiles'];

router.get('/music/search', asyncHandler(async (req, res) => {
  const q = requireQuery(req.query.q || req.query.query, 'q');
  const filter = MUSIC_FILTERS.includes(req.query.filter) ? req.query.filter : 'all';
  const token = req.query.continuation ? String(req.query.continuation) : '';
  const data = token
    ? await musicScraper.musicSearch(q, filter, 1, token)
    : await cachedMusicSearch(q, filter, token);
  res.json({ success: true, ...data });
}));

router.get('/music/suggestions', asyncHandler(async (req, res) => {
  const q = requireQuery(req.query.q || req.query.query, 'q');
  const data = await cachedMusicSuggestions(q);
  res.json({ success: true, ...data });
}));

router.get('/music/song', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const withLyrics = parseBool(req.query.lyrics, true);
  const song = await cachedMusicSong(id, withLyrics);
  res.json({ success: true, song });
}));

router.get('/music/artist', asyncHandler(async (req, res) => {
  const id = requireQuery(req.query.id, 'id');
  const artist = await cachedMusicArtist(id);
  res.json({ success: true, artist });
}));

router.get('/music/album', asyncHandler(async (req, res) => {
  const id = requireQuery(req.query.id, 'id');
  const token = req.query.continuation ? String(req.query.continuation) : '';
  const album = token
    ? await musicScraper.musicAlbum(id, 1, token)
    : await cachedMusicAlbum(id, token);
  res.json({ success: true, album });
}));

router.get('/music/playlist', asyncHandler(async (req, res) => {
  const id = requireQuery(req.query.id, 'id');
  const token = req.query.continuation ? String(req.query.continuation) : '';
  const playlist = token
    ? await musicScraper.musicPlaylist(id, 1, token)
    : await cachedMusicPlaylist(id, token);
  res.json({ success: true, playlist });
}));

router.get('/music/home', asyncHandler(async (req, res) => {
  const data = await cachedMusicHome();
  res.json({ success: true, ...data });
}));

router.get('/music/explore', asyncHandler(async (req, res) => {
  const data = await cachedMusicExplore();
  res.json({ success: true, ...data });
}));

router.get('/music/charts', asyncHandler(async (req, res) => {
  const data = await cachedMusicCharts();
  res.json({ success: true, ...data });
}));

router.get('/music/moods', asyncHandler(async (req, res) => {
  const data = await cachedMusicMoods();
  res.json({ success: true, ...data });
}));

router.get('/music/mood', asyncHandler(async (req, res) => {
  const browseId = requireQuery(req.query.browseId, 'browseId');
  const params = requireQuery(req.query.params, 'params');
  const data = await cachedMusicMood(browseId, params);
  res.json({ success: true, ...data });
}));

router.get('/music/stream', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const track = await cachedMusicStream(id);
  res.json({ success: true, track });
}));

router.get('/music/audio', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const track = await cachedMusicStream(id);
  res.json({
    success: true,
    track: {
      id: track.id,
      title: track.title,
      author: track.author,
      duration: track.duration,
      durationSeconds: track.durationSeconds,
      expiresInSeconds: track.expiresInSeconds,
      expiresAt: track.expiresAt,
      best: track.bestAudio,
      audio: track.audio,
      serverAbrStreamingUrl: track.serverAbrStreamingUrl
    }
  });
}));

router.get('/music/lyrics', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const title = req.query.title ? String(req.query.title).slice(0, 150) : '';
  const artist = req.query.artist ? String(req.query.artist).slice(0, 150) : '';
  const duration = req.query.duration ? Number(req.query.duration) : null;
  const data = await cachedMusicLyrics(id, title, artist, duration);
  res.json({ success: true, ...data });
}));

const HANGUL_INITIALS = [
  'g', 'kk', 'n', 'd', 'tt', 'r', 'm', 'b', 'pp', 's', 'ss',
  '', 'j', 'jj', 'ch', 'k', 't', 'p', 'h'
];
const HANGUL_MEDIALS = [
  'a', 'ae', 'ya', 'yae', 'eo', 'e', 'yeo', 'ye', 'o', 'wa', 'wae',
  'oe', 'yo', 'u', 'wo', 'we', 'wi', 'yu', 'eu', 'ui', 'i'
];
const HANGUL_FINALS = [
  '', 'k', 'k', 'ks', 'n', 'nj', 'nh', 't', 'l', 'lk', 'lm', 'lb',
  'ls', 'lt', 'lp', 'lh', 'm', 'p', 'ps', 't', 't', 'ng', 't', 't',
  'k', 't', 'p', 't'
];

const KANA_MAP = {
  // Hiragana basic & voiced
  'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
  'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
  'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
  'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
  'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
  'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
  'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
  'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
  'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
  'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
  'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
  'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
  'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
  'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
  'わ': 'wa', 'を': 'o', 'ん': 'n',
  'ぁ': 'a', 'ぃ': 'i', 'ぅ': 'u', 'ぇ': 'e', 'ぉ': 'o',
  'ゃ': 'ya', 'ゅ': 'yu', 'ょ': 'yo', 'ゔ': 'vu',
  // Katakana basic & voiced
  'ア': 'a', 'イ': 'i', 'ウ': 'u', 'エ': 'e', 'オ': 'o',
  'カ': 'ka', 'キ': 'ki', 'ク': 'ku', 'ケ': 'ke', 'コ': 'ko',
  'ガ': 'ga', 'ギ': 'gi', 'グ': 'gu', 'ゲ': 'ge', 'ゴ': 'go',
  'サ': 'sa', 'シ': 'shi', 'ス': 'su', 'セ': 'se', 'ソ': 'so',
  'ザ': 'za', 'ジ': 'ji', 'ズ': 'zu', 'ゼ': 'ze', 'ゾ': 'zo',
  'タ': 'ta', 'チ': 'chi', 'ツ': 'tsu', 'テ': 'te', 'ト': 'to',
  'ダ': 'da', 'ヂ': 'ji', 'ヅ': 'zu', 'デ': 'de', 'ド': 'do',
  'ナ': 'na', 'ニ': 'ni', 'ヌ': 'nu', 'ネ': 'ne', 'ノ': 'no',
  'ハ': 'ha', 'ヒ': 'hi', 'フ': 'fu', 'ヘ': 'he', 'ホ': 'ho',
  'バ': 'ba', 'ビ': 'bi', 'ブ': 'bu', 'ベ': 'be', 'ボ': 'bo',
  'パ': 'pa', 'ピ': 'pi', 'プ': 'pu', 'ペ': 'pe', 'ポ': 'po',
  'マ': 'ma', 'ミ': 'mi', 'ム': 'mu', 'メ': 'me', 'モ': 'mo',
  'ヤ': 'ya', 'ユ': 'yu', 'ヨ': 'yo',
  'ラ': 'ra', 'リ': 'ri', 'ル': 'ru', 'レ': 're', 'ロ': 'ro',
  'ワ': 'wa', 'ヲ': 'o', 'ン': 'n',
  'ァ': 'a', 'ィ': 'i', 'ゥ': 'u', 'ェ': 'e', 'ォ': 'o',
  'ャ': 'ya', 'ュ': 'yu', 'ョ': 'yo', 'ヴ': 'vu'
};

const CYRILLIC_MAP = {
  'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo',
  'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
  'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
  'ф': 'f', 'х': 'kh', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'shch',
  'ъ': '', 'ы': 'y', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya'
};

function romanizeLyricText(input) {
  const text = String(input || '').trim();
  if (!text) return null;
  const hasNonLatin = /[\u3040-\u30FF\uAC00-\uD7A3\u0400-\u04FF\u4E00-\u9FFF]/.test(text);
  if (!hasNonLatin) return null;

  let out = '';
  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i];
    const code = ch.charCodeAt(0);

    // Hangul syllable decomposition
    if (code >= 0xac00 && code <= 0xd7a3) {
      const syl = code - 0xac00;
      const ini = Math.floor(syl / 588);
      const med = Math.floor((syl % 588) / 28);
      const fin = syl % 28;
      out += HANGUL_INITIALS[ini] + HANGUL_MEDIALS[med] + HANGUL_FINALS[fin];
      continue;
    }

    // Small tsu (geminate consonant)
    if (ch === 'っ' || ch === 'ッ') {
      const next = KANA_MAP[text[i + 1]] || '';
      if (next && /^[a-z]/.test(next)) out += next[0];
      continue;
    }

    // Prolonged sound mark in Katakana
    if (ch === 'ー') {
      const lastVowel = out.match(/[aeiou]$/i);
      if (lastVowel) out += lastVowel[0];
      continue;
    }

    // Yoon combinations (e.g. きゃ -> kya)
    if (i + 1 < text.length && 'ゃゅょャュョ'.includes(text[i + 1])) {
      const base = KANA_MAP[ch];
      const small = KANA_MAP[text[i + 1]];
      if (base && small) {
        out += base.slice(0, -1) + small;
        i += 1;
        continue;
      }
    }

    if (KANA_MAP[ch]) {
      out += KANA_MAP[ch];
      continue;
    }

    const lower = ch.toLowerCase();
    if (Object.prototype.hasOwnProperty.call(CYRILLIC_MAP, lower)) {
      const mapped = CYRILLIC_MAP[lower];
      out += ch !== lower && mapped ? mapped[0].toUpperCase() + mapped.slice(1) : mapped;
      continue;
    }

    out += ch;
  }

  const normalized = out.replace(/\s+/g, ' ').trim();
  if (!normalized || normalized === text) return null;
  return normalized;
}

async function translateLinesBatch(lines, targetLang) {
  const joined = lines.join('\n');
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 4500);
  try {
    const url = `https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=${encodeURIComponent(targetLang)}&dt=t&q=${encodeURIComponent(joined)}`;
    const upstream = await fetch(url, {
      headers: { 'User-Agent': 'Mozilla/5.0' },
      signal: controller.signal
    });
    if (!upstream.ok) return lines.map(() => null);
    const json = await upstream.json();
    const translatedJoined = Array.isArray(json?.[0])
      ? json[0].map((seg) => (Array.isArray(seg) ? seg[0] || '' : '')).join('')
      : '';
    if (!translatedJoined) return lines.map(() => null);
    const split = translatedJoined.split('\n');
    if (split.length === lines.length) {
      return split.map((s) => s.trim() || null);
    }
    return lines.map((_, idx) => (split[idx] ? split[idx].trim() : null));
  } catch {
    return lines.map(() => null);
  } finally {
    clearTimeout(timer);
  }
}

router.post('/music/lyrics-assist', asyncHandler(async (req, res) => {
  const rawLines = Array.isArray(req.body?.lines) ? req.body.lines : null;
  if (!rawLines || rawLines.length === 0) {
    throw new HttpError('lines array is required', 400);
  }
  if (rawLines.length > 120) {
    throw new HttpError('maximum 120 lines allowed per request', 400);
  }

  const cleanLines = rawLines.map((item) => String(item || '').trim().slice(0, 300));
  const targetLang = ['id', 'en'].includes(req.body?.targetLang) ? req.body.targetLang : 'id';
  const wantRomanize = req.body?.romanize !== false;
  const wantTranslate = req.body?.translate === true;

  const cacheKey = `lyrics-assist|${targetLang}|${wantRomanize ? 1 : 0}|${wantTranslate ? 1 : 0}|${cleanLines.join('\u0001')}`;
  const hit = cache.get(cacheKey);
  if (hit) {
    return res.json({ success: true, ...hit });
  }

  let translated = cleanLines.map(() => null);
  if (wantTranslate) {
    const chunkSize = 15;
    const chunks = [];
    for (let i = 0; i < cleanLines.length; i += chunkSize) {
      chunks.push(cleanLines.slice(i, i + chunkSize));
    }
    const results = await Promise.all(
      chunks.map((chunk) => translateLinesBatch(chunk, targetLang))
    );
    translated = results.flat();
  }

  const lines = cleanLines.map((text, idx) => {
    const tr = wantTranslate ? translated[idx] : null;
    const cleanedTr = tr && tr.toLowerCase() !== text.toLowerCase() ? tr : null;
    return {
      text,
      romanized: wantRomanize ? romanizeLyricText(text) : null,
      translated: cleanedTr
    };
  });

  const payload = { targetLang, lines };
  cache.set(cacheKey, payload, 60 * 60 * 1000);
  res.json({ success: true, ...payload });
}));

router.get('/music/radio', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const data = await cachedMusicRadio(id);
  res.json({ success: true, ...data });
}));

function pickFormatFromStream(stream, quality = 'high', preferMp4 = false) {
  const audioList = (stream.audio ?? []).filter((f) => f.url);
  if (!audioList.length) throw new HttpError('no playable audio stream found', 404);
  const pool = preferMp4
    ? (audioList.filter((f) => f.mimeType?.includes('audio/mp4')).length
      ? audioList.filter((f) => f.mimeType?.includes('audio/mp4'))
      : audioList)
    : audioList;
  const sorted = [...pool].sort((a, b) => (a.bitrate ?? 0) - (b.bitrate ?? 0));
  if (quality === 'low') return sorted[0];
  if (quality === 'medium' && sorted.length > 1) return sorted[Math.floor((sorted.length - 1) / 2)];
  return sorted[sorted.length - 1];
}

function isDisallowedHost(hostname) {
  const host = String(hostname || '').trim().toLowerCase().replace(/^\[|\]$/g, '');
  if (!host) return true;
  if (
    host === 'localhost'
    || host.endsWith('.localhost')
    || host.endsWith('.local')
    || host.endsWith('.internal')
    || host === 'metadata'
    || host === 'metadata.google.internal'
    || host === '0.0.0.0'
    || host === '::'
    || host === '::1'
  ) {
    return true;
  }
  if (/^(0x[0-9a-f]+|0[0-7]+|\d+)$/i.test(host)) return true;

  const ipv4Match = host.match(/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/);
  if (ipv4Match) {
    const octets = ipv4Match.slice(1).map((n) => Number(n));
    if (octets.some((o) => !Number.isInteger(o) || o < 0 || o > 255)) return true;
    const [a, b] = octets;
    if (
      a === 0
      || a === 10
      || a === 127
      || (a === 169 && b === 254)
      || (a === 172 && b >= 16 && b <= 31)
      || (a === 192 && b === 168)
      || (a === 100 && b >= 64 && b <= 127)
      || a >= 224
    ) {
      return true;
    }
  }

  if (host.startsWith('fe80:') || host.startsWith('fc') || host.startsWith('fd')) {
    return true;
  }
  if (host.startsWith('::ffff:')) {
    const mapped = host.slice(7);
    return isDisallowedHost(mapped);
  }
  return false;
}

function assertSafeExternalUrl(rawUrl, { allowedHosts = null, allowHttp = false } = {}) {
  let parsed;
  try {
    parsed = new URL(String(rawUrl || '').trim());
  } catch {
    throw new HttpError('invalid external url', 400);
  }
  const allowedProtocols = allowHttp ? ['https:', 'http:'] : ['https:'];
  if (!allowedProtocols.includes(parsed.protocol)) {
    throw new HttpError('disallowed url scheme', 403);
  }
  if (parsed.username || parsed.password) {
    throw new HttpError('url credentials disallowed', 403);
  }
  const host = parsed.hostname.toLowerCase();
  if (isDisallowedHost(host)) {
    throw new HttpError('restricted upstream host', 403);
  }
  if (allowedHosts && !allowedHosts.has(host)) {
    throw new HttpError('upstream host not allowlisted', 403);
  }
  return parsed;
}

async function fetchWithSafeRedirects(rawUrl, options = {}, { allowedHosts = null, allowHttp = false, maxRedirects = 3 } = {}) {
  let currentUrl = assertSafeExternalUrl(rawUrl, { allowedHosts, allowHttp }).toString();
  for (let hop = 0; hop <= maxRedirects; hop += 1) {
    const resp = await fetch(currentUrl, {
      ...options,
      redirect: 'manual'
    });
    if (resp.status >= 300 && resp.status < 400) {
      const location = resp.headers.get('location');
      if (!location || hop === maxRedirects) {
        try { resp.body?.cancel?.(); } catch {}
        throw new HttpError('upstream redirect rejected', 403);
      }
      const nextParsed = assertSafeExternalUrl(new URL(location, currentUrl).toString(), { allowedHosts, allowHttp });
      currentUrl = nextParsed.toString();
      continue;
    }
    return resp;
  }
  throw new HttpError('too many upstream redirects', 403);
}

async function readResponseTextWithLimit(resp, maxBytes = 2 * 1024 * 1024) {
  if (!resp.body) return '';
  const reader = resp.body.getReader();
  const chunks = [];
  let total = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (!value) continue;
      total += value.byteLength;
      if (total > maxBytes) {
        throw new HttpError('upstream response exceeds maximum allowed size', 413);
      }
      chunks.push(Buffer.from(value));
    }
  } finally {
    try { reader.releaseLock(); } catch {}
  }
  return Buffer.concat(chunks).toString('utf8');
}

router.get('/music/proxy-stream', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const quality = ['high', 'medium', 'low'].includes(req.query.quality) ? req.query.quality : 'high';
  const preferMp4 = req.query.format === 'mp4';

  let streamData = await cachedMusicStream(id);
  let format = pickFormatFromStream(streamData, quality, preferMp4);

  const rangeHeader = req.headers.range;
  const buildUpstreamHeaders = () => {
    const h = {
      'User-Agent': 'com.google.ios.youtube/21.03.38 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)',
      Accept: '*/*'
    };
    if (rangeHeader) h.Range = rangeHeader;
    return h;
  };

  let upstream = await fetchWithSafeRedirects(format.url, { headers: buildUpstreamHeaders() }, { allowHttp: false, maxRedirects: 2 });
  if (upstream.status === 403 || upstream.status === 410) {
    streamData = await musicScraper.musicStream(id);
    cache.set(`mstream|${id}`, streamData, 60 * 60 * 1000);
    format = pickFormatFromStream(streamData, quality, preferMp4);
    upstream = await fetchWithSafeRedirects(format.url, { headers: buildUpstreamHeaders() }, { allowHttp: false, maxRedirects: 2 });
  }

  if (!upstream.ok && upstream.status !== 206) {
    throw new UpstreamError(`upstream audio stream returned HTTP ${upstream.status}`);
  }

  const contentType = upstream.headers.get('content-type') || (format.mimeType ? format.mimeType.split(';')[0] : 'audio/mp4');
  const contentLength = upstream.headers.get('content-length');
  const contentRange = upstream.headers.get('content-range');

  res.status(upstream.status === 206 ? 206 : 200);
  res.setHeader('Content-Type', contentType);
  res.setHeader('Accept-Ranges', 'bytes');
  res.setHeader('Cache-Control', 'public, max-age=1800');
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  if (contentLength) res.setHeader('Content-Length', contentLength);
  if (contentRange) res.setHeader('Content-Range', contentRange);

  if (req.method === 'HEAD') {
    res.end();
    return;
  }

  if (!upstream.body) {
    res.end();
    return;
  }

  const nodeStream = Readable.fromWeb(upstream.body);
  req.on('close', () => {
    if (!nodeStream.destroyed) nodeStream.destroy();
  });
  nodeStream.on('error', () => {
    if (!res.headersSent) res.status(502).end();
    else res.end();
  });
  nodeStream.pipe(res);
}));

function pickVideoFromStream(stream, quality = 'medium') {
  const videoList = (stream.video ?? []).filter((f) => f.url);
  if (!videoList.length) throw new HttpError('no playable video stream found', 404);
  const mp4Pool = videoList.filter((f) => f.mimeType?.includes('video/mp4'));
  const pool = mp4Pool.length ? mp4Pool : videoList;
  const avcPool = pool.filter((f) => /avc1/i.test(f.codecs || '') || !f.codecs);
  const preferredPool = avcPool.length ? avcPool : pool;
  const under720 = preferredPool.filter((f) => !f.height || f.height <= 720);
  const candidates = (quality === 'high' ? preferredPool : (under720.length ? under720 : preferredPool));
  const sorted = [...candidates].sort((a, b) => (a.bitrate ?? 0) - (b.bitrate ?? 0));
  if (quality === 'low') return sorted[0];
  if (quality === 'medium' && sorted.length > 1) return sorted[Math.floor((sorted.length - 1) / 2)];
  return sorted[sorted.length - 1];
}

router.get('/music/proxy-video', asyncHandler(async (req, res) => {
  const id = extractVideoId(requireQuery(req.query.id || req.query.v, 'id'));
  if (!id) throw new HttpError('invalid video id or url', 400);
  const quality = ['high', 'medium', 'low'].includes(req.query.quality) ? req.query.quality : 'medium';

  let streamData = await cachedMusicStream(id);
  let format = pickVideoFromStream(streamData, quality);

  const rangeHeader = req.headers.range;
  const buildUpstreamHeaders = () => {
    const h = {
      'User-Agent': 'com.google.ios.youtube/21.03.38 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)',
      Accept: '*/*'
    };
    if (rangeHeader) h.Range = rangeHeader;
    return h;
  };

  let upstream = await fetchWithSafeRedirects(format.url, { headers: buildUpstreamHeaders() }, { allowHttp: false, maxRedirects: 2 });
  if (upstream.status === 403 || upstream.status === 410) {
    streamData = await musicScraper.musicStream(id);
    cache.set(`mstream|${id}`, streamData, 60 * 60 * 1000);
    format = pickVideoFromStream(streamData, quality);
    upstream = await fetchWithSafeRedirects(format.url, { headers: buildUpstreamHeaders() }, { allowHttp: false, maxRedirects: 2 });
  }

  if (!upstream.ok && upstream.status !== 206) {
    throw new UpstreamError(`upstream video stream returned HTTP ${upstream.status}`);
  }

  const contentType = upstream.headers.get('content-type') || (format.mimeType ? format.mimeType.split(';')[0] : 'video/mp4');
  const contentLength = upstream.headers.get('content-length');
  const contentRange = upstream.headers.get('content-range');

  res.status(upstream.status === 206 ? 206 : 200);
  res.setHeader('Content-Type', contentType);
  res.setHeader('Accept-Ranges', 'bytes');
  res.setHeader('Cache-Control', 'public, max-age=1800');
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  if (contentLength) res.setHeader('Content-Length', contentLength);
  if (contentRange) res.setHeader('Content-Range', contentRange);

  if (req.method === 'HEAD') {
    res.end();
    return;
  }

  if (!upstream.body) {
    res.end();
    return;
  }

  const nodeStream = Readable.fromWeb(upstream.body);
  req.on('close', () => {
    if (!nodeStream.destroyed) nodeStream.destroy();
  });
  nodeStream.on('error', () => {
    if (!res.headersSent) res.status(502).end();
    else res.end();
  });
  nodeStream.pipe(res);
}));

const ALLOWED_ARTWORK_HOSTS = new Set([
  'i.ytimg.com',
  'lh3.googleusercontent.com',
  'yt3.ggpht.com',
  'yt3.googleusercontent.com',
  'music.youtube.com'
]);

router.get('/music/artwork', asyncHandler(async (req, res) => {
  const rawUrl = requireQuery(req.query.url, 'url');
  const parsed = assertSafeExternalUrl(rawUrl, {
    allowedHosts: ALLOWED_ARTWORK_HOSTS,
    allowHttp: false
  });
  const upstream = await fetchWithSafeRedirects(
    parsed.toString(),
    { headers: { 'User-Agent': 'Mozilla/5.0' }, signal: AbortSignal.timeout(10000) },
    { allowedHosts: ALLOWED_ARTWORK_HOSTS, allowHttp: false, maxRedirects: 2 }
  );
  if (!upstream.ok || !upstream.body) {
    throw new UpstreamError(`artwork fetch failed (${upstream.status})`);
  }
  const contentType = (upstream.headers.get('content-type') || 'image/jpeg').split(';')[0].trim().toLowerCase();
  if (!contentType.startsWith('image/')) {
    try { upstream.body.cancel?.(); } catch {}
    throw new HttpError('upstream artwork did not return an image content type', 502);
  }
  res.setHeader('Content-Type', contentType);
  res.setHeader('Cache-Control', 'public, max-age=86400');
  const nodeStream = Readable.fromWeb(upstream.body);
  req.on('close', () => {
    if (!nodeStream.destroyed) nodeStream.destroy();
  });
  nodeStream.on('error', () => {
    if (!res.headersSent) res.status(502).end();
    else res.end();
  });
  nodeStream.pipe(res);
}));

const DOWNLOAD_TYPES = ['video', 'audio'];

async function runDownloader(fn, req, res) {
  const url = requireQuery(req.query.url || req.query.id || req.query.v, 'url');
  const videoId = extractVideoId(url);
  if (!videoId) throw new HttpError('invalid youtube url or video id', 400);
  const type = DOWNLOAD_TYPES.includes(req.query.type) ? req.query.type : 'video';
  const quality = req.query.quality ? String(req.query.quality) : null;
  const result = await fn(url, { type, quality });
  res.json({ success: true, ...result });
}

router.get('/download/v1', downloadRateLimit, asyncHandler(async (req, res) => {
  await runDownloader(downloadV1, req, res);
}));

router.get('/download/v2', downloadRateLimit, asyncHandler(async (req, res) => {
  await runDownloader(downloadV2, req, res);
}));

router.get('/download/v3', downloadRateLimit, asyncHandler(async (req, res) => {
  await runDownloader(downloadV3, req, res);
}));

router.get('/download/all', downloadRateLimit, asyncHandler(async (req, res) => {
  const url = requireQuery(req.query.url || req.query.id || req.query.v, 'url');
  const videoId = extractVideoId(url);
  if (!videoId) throw new HttpError('invalid youtube url or video id', 400);
  const type = DOWNLOAD_TYPES.includes(req.query.type) ? req.query.type : 'video';

  const failures = [];
  for (const [engine, fn] of [['v1', downloadV1], ['v2', downloadV2], ['v3', downloadV3]]) {
    try {
      const result = await fn(url, { type, quality: null });
      return res.json({ success: true, winner: engine, result, failures });
    } catch (err) {
      failures.push({ engine, error: err.message });
    }
  }
  throw new UpstreamError('all download engines failed', failures);
}));

const listenRooms = new Map();
const LISTEN_ROOM_TTL_MS = 3 * 60 * 60 * 1000;
const MAX_LISTEN_ROOMS = 2000;
const ROOM_CODE_RE = /^[A-Z2-9]{6}$/;

const GLOBAL_CHAT_FILE = path.resolve(process.cwd(), 'data', 'global-chat.json');
const REPORTS_FILE = path.resolve(process.cwd(), 'data', 'chat-reports.json');
const MAX_GLOBAL_CHAT = 200;
const ONLINE_WINDOW_MS = 90 * 1000;
const globalOnlineClients = new Map();
let globalChatCache = null;

function timingSafeEqualToken(provided, expected) {
  const hashA = createHash('sha256').update(String(provided || '')).digest();
  const hashB = createHash('sha256').update(String(expected || '')).digest();
  return cryptoTimingSafeEqual(hashA, hashB);
}

function sanitizeParticipantName(raw, fallback) {
  const cleaned = String(raw || '')
    .replace(/[\u0000-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g, '')
    .trim()
    .slice(0, 32);
  return cleaned || fallback;
}

function sanitizeChatText(raw, maxLen = 600) {
  return String(raw || '')
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g, '')
    .trim()
    .slice(0, maxLen);
}

function loadGlobalChat() {
  if (globalChatCache) return globalChatCache;
  try {
    if (fs.existsSync(GLOBAL_CHAT_FILE)) {
      const parsed = JSON.parse(fs.readFileSync(GLOBAL_CHAT_FILE, 'utf8'));
      if (Array.isArray(parsed)) {
        globalChatCache = parsed.slice(-MAX_GLOBAL_CHAT);
        return globalChatCache;
      }
    }
  } catch {
    // fallback
  }
  globalChatCache = [];
  return globalChatCache;
}

function persistGlobalChat(list) {
  globalChatCache = list.slice(-MAX_GLOBAL_CHAT);
  try {
    const dir = path.dirname(GLOBAL_CHAT_FILE);
    fs.mkdirSync(dir, { recursive: true, mode: 0o700 });
    const tmp = `${GLOBAL_CHAT_FILE}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(globalChatCache, null, 2), { encoding: 'utf8', mode: 0o600 });
    fs.renameSync(tmp, GLOBAL_CHAT_FILE);
  } catch (err) {
    console.warn(`[global-chat] persist skipped: ${err.message}`);
  }
  return globalChatCache;
}

function appendChatReport(report) {
  try {
    const dir = path.dirname(REPORTS_FILE);
    fs.mkdirSync(dir, { recursive: true, mode: 0o700 });
    let list = [];
    if (fs.existsSync(REPORTS_FILE)) {
      const parsed = JSON.parse(fs.readFileSync(REPORTS_FILE, 'utf8'));
      if (Array.isArray(parsed)) list = parsed;
    }
    list.push(report);
    if (list.length > 500) list = list.slice(-500);
    const tmp = `${REPORTS_FILE}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(list, null, 2), { encoding: 'utf8', mode: 0o600 });
    fs.renameSync(tmp, REPORTS_FILE);
  } catch {
    // ignore report persistence error
  }
}

function resolveParticipantIdentity(req, fallbackName = 'Pendengar') {
  const claims = optionalUserAuth(req);
  const stored = claims ? getUserById(claims.sub) : null;
  const id = stored?.id || claims?.sub || sanitizeParticipantName(req.body?.userId || req.body?.clientId, '');
  const name = stored?.name || claims?.name || sanitizeParticipantName(req.body?.memberName || req.body?.hostName || req.body?.name, fallbackName);
  const username = stored?.username || normalizeUsername(req.body?.username || '');
  const picture = stored?.picture || '';
  return { id, name, username, picture };
}

function sanitizeRoomTrack(rawTrack) {
  if (!rawTrack || typeof rawTrack !== 'object' || Array.isArray(rawTrack)) {
    return null;
  }
  const id = String(rawTrack.id || rawTrack.videoId || '').trim().slice(0, 64);
  const title = String(rawTrack.title || '').replace(/[\u0000-\u001F\u007F]/g, '').trim().slice(0, 180);
  if (!id || !title) return null;

  const artists = Array.isArray(rawTrack.artists)
    ? rawTrack.artists.slice(0, 8).map((a) => ({
        id: a?.id ? String(a.id).trim().slice(0, 64) : null,
        name: String(a?.name || '').replace(/[\u0000-\u001F\u007F]/g, '').trim().slice(0, 80)
      })).filter((a) => a.name)
    : [];

  const thumbnails = Array.isArray(rawTrack.thumbnails)
    ? rawTrack.thumbnails.slice(0, 4).map((t) => {
        const rawUrl = String(t?.url || '').trim();
        let safeThumb = '';
        if (rawUrl) {
          try {
            const p = new URL(rawUrl);
            if (p.protocol === 'https:' || p.protocol === 'http:') safeThumb = p.toString().slice(0, 500);
          } catch {}
        }
        return safeThumb ? {
          url: safeThumb,
          width: Number.isFinite(Number(t?.width)) ? Math.max(0, Math.min(4096, Number(t.width))) : null,
          height: Number.isFinite(Number(t?.height)) ? Math.max(0, Math.min(4096, Number(t.height))) : null
        } : null;
      }).filter(Boolean)
    : [];

  let thumbnailUrl = null;
  if (typeof rawTrack.thumbnailUrl === 'string' && rawTrack.thumbnailUrl.trim()) {
    try {
      const p = new URL(rawTrack.thumbnailUrl.trim());
      if (p.protocol === 'https:' || p.protocol === 'http:') {
        thumbnailUrl = p.toString().slice(0, 500);
      }
    } catch {}
  }

  return {
    id,
    title,
    type: String(rawTrack.type || 'song').slice(0, 24),
    artist: typeof rawTrack.artist === 'string'
      ? rawTrack.artist.replace(/[\u0000-\u001F\u007F]/g, '').trim().slice(0, 120)
      : undefined,
    artists,
    durationSeconds: Number.isFinite(Number(rawTrack.durationSeconds))
      ? Math.max(0, Math.min(86400, Math.round(Number(rawTrack.durationSeconds))))
      : null,
    thumbnails,
    thumbnailUrl,
    isVideo: Boolean(rawTrack.isVideo),
    explicit: Boolean(rawTrack.explicit)
  };
}

function clampPositionMs(val) {
  const num = Number(val);
  if (!Number.isFinite(num) || num < 0) return 0;
  return Math.min(86400000, Math.floor(num));
}

function cleanupListenRooms() {
  const now = Date.now();
  for (const [code, room] of listenRooms.entries()) {
    if (now - room.updatedAt > LISTEN_ROOM_TTL_MS) {
      listenRooms.delete(code);
    }
  }
  while (listenRooms.size >= MAX_LISTEN_ROOMS) {
    let oldestCode = null;
    let oldestUpdated = Infinity;
    for (const [code, room] of listenRooms.entries()) {
      if (room.updatedAt < oldestUpdated) {
        oldestUpdated = room.updatedAt;
        oldestCode = code;
      }
    }
    if (!oldestCode) break;
    listenRooms.delete(oldestCode);
  }
}

function getOnlineChatCount(clientId = null) {
  const now = Date.now();
  for (const [id, lastMs] of globalOnlineClients.entries()) {
    if (now - lastMs > ONLINE_WINDOW_MS) globalOnlineClients.delete(id);
  }
  if (clientId) {
    const cleanId = sanitizeChatText(clientId, 64);
    if (cleanId) globalOnlineClients.set(cleanId, now);
  }
  return Math.max(1, globalOnlineClients.size + listenRooms.size);
}

function generateRoomCode() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = randomBytes(6);
  let out = '';
  for (let i = 0; i < 6; i += 1) {
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}

function serializeRoom(room, includeHostToken = false) {
  const payload = {
    success: true,
    roomCode: room.roomCode,
    name: room.name || `Ruang ${room.hostName}`,
    hostId: room.hostId || '',
    hostName: room.hostName,
    hostUsername: room.hostUsername || '',
    isPublic: room.isPublic !== false,
    allowAllControl: Boolean(room.allowAllControl),
    allowRequests: room.allowRequests !== false,
    members: room.members,
    memberProfiles: room.memberProfiles || [],
    track: room.track,
    queue: room.queue || [],
    requests: room.requests || [],
    messages: (room.messages || []).slice(-80),
    isPlaying: room.isPlaying,
    positionMs: room.positionMs,
    updatedAt: room.updatedAt
  };
  if (includeHostToken) {
    payload.hostToken = room.hostToken;
  }
  return payload;
}

function assertRoomControlAllowed(room, req) {
  const hostToken = String(req.body?.hostToken || '').trim();
  if (hostToken && timingSafeEqualToken(hostToken, room.hostToken)) {
    return true;
  }
  if (room.allowAllControl) {
    const ident = resolveParticipantIdentity(req, '');
    const inProfiles = ident.id && (room.memberProfiles || []).some((m) => m.id === ident.id);
    const inNames = ident.name && (room.members || []).includes(ident.name);
    if (inProfiles || inNames || room.members.length > 0) {
      return true;
    }
  }
  throw new HttpError('Hanya host atau anggota yang diizinkan yang dapat mengatur musik', 403);
}

router.get('/listen-together/rooms', noStore, (req, res) => {
  cleanupListenRooms();
  const rooms = Array.from(listenRooms.values())
    .filter((room) => room.isPublic !== false)
    .sort((a, b) => b.updatedAt - a.updatedAt)
    .slice(0, 50)
    .map((room) => ({
      roomCode: room.roomCode,
      name: room.name || `Ruang ${room.hostName}`,
      hostName: room.hostName,
      hostUsername: room.hostUsername || '',
      memberCount: Array.isArray(room.members) ? room.members.length : 1,
      members: room.members.slice(0, 8),
      memberProfiles: (room.memberProfiles || []).slice(0, 8),
      track: room.track,
      isPlaying: Boolean(room.isPlaying),
      allowAllControl: Boolean(room.allowAllControl),
      allowRequests: room.allowRequests !== false,
      updatedAt: room.updatedAt
    }));
  res.json({
    success: true,
    total: rooms.length,
    onlineCount: getOnlineChatCount(req.query.clientId),
    rooms
  });
});

router.post('/listen-together/host', noStore, (req, res) => {
  cleanupListenRooms();
  let roomCode = generateRoomCode();
  while (listenRooms.has(roomCode)) roomCode = generateRoomCode();

  const identity = resolveParticipantIdentity(req, 'Host');
  const hostName = sanitizeParticipantName(req.body?.hostName || identity.name, 'Host');
  const roomName = sanitizeParticipantName(req.body?.name, `Ruang ${hostName}`);
  const hostToken = randomBytes(24).toString('hex');

  const hostProfile = {
    id: identity.id || `host:${hostName.toLowerCase()}`,
    name: hostName,
    username: identity.username || sanitizeParticipantName(req.body?.hostUsername, '').toLowerCase(),
    picture: identity.picture || '',
    isHost: true
  };

  const room = {
    roomCode,
    name: roomName,
    hostToken,
    hostId: hostProfile.id,
    hostName,
    hostUsername: hostProfile.username,
    isPublic: req.body?.isPublic !== undefined ? Boolean(req.body.isPublic) : true,
    allowAllControl: Boolean(req.body?.allowAllControl),
    allowRequests: req.body?.allowRequests !== undefined ? Boolean(req.body.allowRequests) : true,
    members: [hostName],
    memberProfiles: [hostProfile],
    track: sanitizeRoomTrack(req.body?.track),
    queue: [],
    requests: [],
    messages: [],
    kickedIds: [],
    isPlaying: Boolean(req.body?.isPlaying),
    positionMs: clampPositionMs(req.body?.positionMs),
    updatedAt: Date.now()
  };
  listenRooms.set(roomCode, room);
  res.json(serializeRoom(room, true));
});

router.post('/listen-together/join', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  if (!ROOM_CODE_RE.test(code) || !listenRooms.has(code)) {
    throw new HttpError('Ruang Dengar Bersama tidak ditemukan atau telah berakhir', 404);
  }
  const room = listenRooms.get(code);
  const identity = resolveParticipantIdentity(req, 'Guest');
  const memberName = sanitizeParticipantName(req.body?.memberName || identity.name, 'Guest');
  const memberId = identity.id || `guest:${memberName.toLowerCase()}`;
  const memberUsername = identity.username || sanitizeParticipantName(req.body?.username, '').toLowerCase();

  if ((room.kickedIds || []).includes(memberId) || (room.kickedIds || []).includes(memberName.toLowerCase())) {
    throw new HttpError('Kamu telah dikeluarkan dari ruang ini oleh host', 403);
  }

  if (!room.members.includes(memberName)) {
    room.members = [...room.members.slice(0, 24), memberName];
  }
  const profiles = Array.isArray(room.memberProfiles) ? room.memberProfiles : [];
  const idx = profiles.findIndex((p) => (memberId && p.id === memberId) || p.name === memberName);
  const nextProfile = {
    id: memberId,
    name: memberName,
    username: memberUsername,
    picture: identity.picture || '',
    isHost: idx >= 0 ? Boolean(profiles[idx].isHost) : false
  };
  if (idx >= 0) profiles[idx] = nextProfile;
  else if (profiles.length < 25) profiles.push(nextProfile);
  room.memberProfiles = profiles;
  room.updatedAt = Date.now();

  res.json(serializeRoom(room, false));
});

router.get('/listen-together/state', noStore, (req, res) => {
  cleanupListenRooms();
  const code = requireQuery(req.query.code || req.query.roomCode, 'code').toUpperCase();
  if (!ROOM_CODE_RE.test(code)) {
    throw new HttpError('Invalid Listen Together room code', 400);
  }
  const room = listenRooms.get(code);
  if (!room) {
    throw new HttpError('Listen Together room not found or expired', 404);
  }
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/sync', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  if (!ROOM_CODE_RE.test(code)) {
    throw new HttpError('Invalid Listen Together room code', 400);
  }
  const room = listenRooms.get(code);
  if (!room) {
    throw new HttpError('Listen Together room not found or expired', 404);
  }
  assertRoomControlAllowed(room, req);
  if (req.body?.track !== undefined) {
    room.track = sanitizeRoomTrack(req.body.track);
  }
  if (req.body?.isPlaying !== undefined) {
    room.isPlaying = Boolean(req.body.isPlaying);
  }
  if (req.body?.positionMs !== undefined) {
    room.positionMs = clampPositionMs(req.body.positionMs);
  }
  room.updatedAt = Date.now();
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/settings', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const hostToken = String(req.body?.hostToken || '').trim();
  const room = listenRooms.get(code);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  if (!hostToken || !timingSafeEqualToken(hostToken, room.hostToken)) {
    throw new HttpError('Hanya host yang dapat mengubah pengaturan ruang', 403);
  }
  if (req.body?.name !== undefined) {
    room.name = sanitizeParticipantName(req.body.name, room.name);
  }
  if (req.body?.isPublic !== undefined) {
    room.isPublic = Boolean(req.body.isPublic);
  }
  if (req.body?.allowAllControl !== undefined) {
    room.allowAllControl = Boolean(req.body.allowAllControl);
  }
  if (req.body?.allowRequests !== undefined) {
    room.allowRequests = Boolean(req.body.allowRequests);
  }
  room.updatedAt = Date.now();
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/regenerate-code', noStore, (req, res) => {
  cleanupListenRooms();
  const oldCode = String(req.body?.roomCode || '').trim().toUpperCase();
  const hostToken = String(req.body?.hostToken || '').trim();
  const room = listenRooms.get(oldCode);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  if (!hostToken || !timingSafeEqualToken(hostToken, room.hostToken)) {
    throw new HttpError('Hanya host yang dapat mengganti kode ruang', 403);
  }
  let nextCode = generateRoomCode();
  while (listenRooms.has(nextCode)) nextCode = generateRoomCode();
  listenRooms.delete(oldCode);
  room.roomCode = nextCode;
  room.updatedAt = Date.now();
  listenRooms.set(nextCode, room);
  res.json(serializeRoom(room, true));
});

router.post('/listen-together/queue', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const room = listenRooms.get(code);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  assertRoomControlAllowed(room, req);

  const action = String(req.body?.action || 'add').trim();
  if (action === 'add') {
    const t = sanitizeRoomTrack(req.body?.track);
    if (!t) throw new HttpError('Data lagu tidak valid', 400);
    if (!room.track) {
      room.track = t;
      room.isPlaying = true;
      room.positionMs = 0;
    } else {
      room.queue = [...(room.queue || []).slice(0, 39), t];
    }
  } else if (action === 'remove') {
    const idx = Number(req.body?.index);
    if (Number.isInteger(idx) && idx >= 0 && idx < (room.queue || []).length) {
      room.queue.splice(idx, 1);
    }
  } else if (action === 'next') {
    if (Array.isArray(room.queue) && room.queue.length > 0) {
      room.track = room.queue.shift();
      room.isPlaying = true;
      room.positionMs = 0;
    }
  } else if (action === 'clear') {
    room.queue = [];
  }
  room.updatedAt = Date.now();
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/request', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const room = listenRooms.get(code);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  const action = String(req.body?.action || 'submit').trim();

  if (action === 'submit' || action === 'add') {
    if (!room.allowRequests) {
      throw new HttpError('Host menonaktifkan permintaan lagu', 403);
    }
    const track = sanitizeRoomTrack(req.body?.track);
    if (!track) throw new HttpError('Data lagu tidak valid', 400);
    const identity = resolveParticipantIdentity(req, 'Anggota');
    const entry = {
      id: `req_${randomBytes(6).toString('hex')}`,
      track,
      requestedBy: identity.name,
      requestedUsername: identity.username,
      createdAt: Date.now()
    };
    room.requests = [...(room.requests || []).slice(0, 29), entry];
    room.updatedAt = Date.now();
    return res.json(serializeRoom(room, false));
  }

  const hostToken = String(req.body?.hostToken || '').trim();
  if (!hostToken || !timingSafeEqualToken(hostToken, room.hostToken)) {
    throw new HttpError('Hanya host yang dapat mengelola permintaan lagu', 403);
  }
  const requestId = String(req.body?.requestId || '').trim();
  const reqIdx = (room.requests || []).findIndex((r) => r.id === requestId);
  if (reqIdx < 0) {
    throw new HttpError('Permintaan lagu tidak ditemukan', 404);
  }
  const [reqItem] = room.requests.splice(reqIdx, 1);
  if (action === 'approve' && reqItem?.track) {
    if (!room.track) {
      room.track = reqItem.track;
      room.isPlaying = true;
      room.positionMs = 0;
    } else {
      room.queue = [...(room.queue || []).slice(0, 39), reqItem.track];
    }
  }
  room.updatedAt = Date.now();
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/kick', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const hostToken = String(req.body?.hostToken || '').trim();
  const room = listenRooms.get(code);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  if (!hostToken || !timingSafeEqualToken(hostToken, room.hostToken)) {
    throw new HttpError('Hanya host yang dapat mengeluarkan anggota', 403);
  }
  const targetId = String(req.body?.memberId || '').trim();
  const targetName = sanitizeParticipantName(req.body?.memberName, '');
  if (!targetId && !targetName) {
    throw new HttpError('Target anggota wajib dipilih', 400);
  }
  room.memberProfiles = (room.memberProfiles || []).filter((m) => {
    if (m.isHost) return true;
    if (targetId && m.id === targetId) return false;
    if (targetName && m.name === targetName) return false;
    return true;
  });
  room.members = (room.members || []).filter((name) => name === room.hostName || name !== targetName);
  if (targetId && targetId !== room.hostId) {
    room.kickedIds = [...new Set([...(room.kickedIds || []), targetId])].slice(-100);
  }
  if (targetName && targetName !== room.hostName) {
    room.kickedIds = [...new Set([...(room.kickedIds || []), targetName.toLowerCase()])].slice(-100);
  }
  room.updatedAt = Date.now();
  res.json(serializeRoom(room, false));
});

router.post('/listen-together/leave', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const room = listenRooms.get(code);
  if (!room) return res.json({ success: true });
  const identity = resolveParticipantIdentity(req, '');
  const memberName = sanitizeParticipantName(req.body?.memberName || identity.name, '');
  room.memberProfiles = (room.memberProfiles || []).filter(
    (m) => m.isHost || ((identity.id ? m.id !== identity.id : true) && (memberName ? m.name !== memberName : true))
  );
  room.members = (room.members || []).filter((n) => n === room.hostName || n !== memberName);
  room.updatedAt = Date.now();
  res.json({ success: true });
});

router.post('/listen-together/end', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const hostToken = String(req.body?.hostToken || '').trim();
  const room = listenRooms.get(code);
  if (!room) return res.json({ success: true });
  if (!hostToken || !timingSafeEqualToken(hostToken, room.hostToken)) {
    throw new HttpError('Hanya host yang dapat mengakhiri ruang', 403);
  }
  listenRooms.delete(code);
  res.json({ success: true });
});

router.post('/listen-together/chat', noStore, (req, res) => {
  cleanupListenRooms();
  const code = String(req.body?.roomCode || '').trim().toUpperCase();
  const room = listenRooms.get(code);
  if (!room) throw new HttpError('Ruang tidak ditemukan', 404);
  const text = sanitizeChatText(req.body?.text, 500);
  if (!text) throw new HttpError('Pesan tidak boleh kosong', 400);

  const identity = resolveParticipantIdentity(req, 'Anggota');
  const msg = {
    id: `rmsg_${randomBytes(6).toString('hex')}`,
    senderId: identity.id || '',
    senderName: sanitizeParticipantName(req.body?.senderName || identity.name, 'Anggota'),
    senderUsername: identity.username || '',
    senderPicture: identity.picture || '',
    text,
    type: 'text',
    createdAt: Date.now()
  };
  room.messages = [...(room.messages || []).slice(-119), msg];
  room.updatedAt = Date.now();
  res.json({ success: true, message: msg, messages: room.messages.slice(-80) });
});

router.get('/listen-together/global-chat', noStore, (req, res) => {
  cleanupListenRooms();
  const messages = loadGlobalChat();
  const onlineCount = getOnlineChatCount(req.query.clientId);
  res.json({
    success: true,
    onlineCount,
    messages: messages.slice(-100)
  });
});

router.post('/listen-together/global-chat', noStore, (req, res) => {
  cleanupListenRooms();
  const claims = requireUserAuth(req);
  const user = getUserById(claims.sub) || {
    id: claims.sub,
    name: claims.name,
    username: '',
    picture: ''
  };
  const username = normalizeUsername(user.username || req.body?.username || '');
  if (!username) {
    throw new HttpError('Pilih username terlebih dahulu sebelum mengirim pesan', 400);
  }

  const msgType = req.body?.type === 'room_invite' ? 'room_invite' : 'text';
  const text = sanitizeChatText(req.body?.text, 600);
  let roomInvite = null;

  if (msgType === 'room_invite') {
    const roomCode = String(req.body?.roomInvite?.roomCode || req.body?.roomCode || '').trim().toUpperCase();
    const room = listenRooms.get(roomCode);
    if (!room) {
      throw new HttpError('Ruang Dengar Bersama sudah berakhir', 404);
    }
    roomInvite = {
      roomCode: room.roomCode,
      roomName: room.name || `Ruang ${room.hostName}`,
      hostUsername: room.hostUsername || username,
      trackTitle: room.track?.title || 'Belum ada lagu diputar',
      trackArtist: room.track?.artist || (room.track?.artists?.[0]?.name || ''),
      trackThumb: room.track?.thumbnailUrl || (room.track?.thumbnails?.[0]?.url || ''),
      memberCount: Array.isArray(room.members) ? room.members.length : 1
    };
  } else if (!text) {
    throw new HttpError('Pesan tidak boleh kosong', 400);
  }

  let replyTo = null;
  if (req.body?.replyTo && typeof req.body.replyTo === 'object' && !Array.isArray(req.body.replyTo)) {
    const rId = sanitizeChatText(req.body.replyTo.id, 64);
    const rSender = sanitizeParticipantName(req.body.replyTo.senderName, '');
    const rText = sanitizeChatText(req.body.replyTo.text, 160);
    if (rId && rSender) {
      replyTo = { id: rId, senderName: rSender, text: rText };
    }
  }

  const msg = {
    id: `gmsg_${randomBytes(6).toString('hex')}`,
    senderId: user.id,
    senderName: user.name || 'Archys Listener',
    senderUsername: username,
    senderPicture: user.picture || '',
    type: msgType,
    text: text || (roomInvite ? roomInvite.roomName : ''),
    replyTo,
    roomInvite,
    createdAt: Date.now()
  };

  const next = persistGlobalChat([...loadGlobalChat(), msg]);
  res.json({
    success: true,
    onlineCount: getOnlineChatCount(req.body?.clientId || user.id),
    message: msg,
    messages: next.slice(-100)
  });
});

router.post('/listen-together/global-chat/report', noStore, (req, res) => {
  const claims = optionalUserAuth(req);
  const messageId = sanitizeChatText(req.body?.messageId, 64);
  if (!messageId) throw new HttpError('messageId required', 400);
  appendChatReport({
    id: `rep_${randomBytes(5).toString('hex')}`,
    messageId,
    reason: sanitizeChatText(req.body?.reason || 'Dilaporkan pengguna', 200),
    reportedBy: claims?.sub || 'anonymous',
    createdAt: new Date().toISOString()
  });
  res.json({ success: true });
});

function decodeHtmlEntities(str) {
  return String(str || '')
    .replace(/&amp;/g, '&')
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .trim();
}

const EXTERNAL_PLAYLIST_HOSTS = new Set([
  'open.spotify.com',
  'spotify.com',
  'www.spotify.com',
  'music.apple.com'
]);

async function resolveExternalPlaylistMetadata(rawUrl) {
  let parsed;
  try {
    parsed = new URL(String(rawUrl || '').trim());
  } catch {
    throw new HttpError('Tautan playlist tidak valid', 400);
  }
  if (parsed.protocol !== 'https:' || parsed.username || parsed.password) {
    throw new HttpError('Tautan playlist harus menggunakan HTTPS yang valid', 400);
  }
  const host = parsed.hostname.toLowerCase();
  if (!EXTERNAL_PLAYLIST_HOSTS.has(host)) {
    throw new HttpError('Gunakan tautan playlist/album Spotify atau Apple Music yang valid', 400);
  }
  const isSpotify = host.endsWith('spotify.com');
  const isApple = host === 'music.apple.com';

  const resp = await fetchWithSafeRedirects(
    parsed.toString(),
    {
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
        'Accept-Language': 'id-ID,id;q=0.9,en-US;q=0.8,en;q=0.7'
      },
      signal: AbortSignal.timeout(12000)
    },
    { allowedHosts: EXTERNAL_PLAYLIST_HOSTS, allowHttp: false, maxRedirects: 3 }
  );

  if (!resp.ok) {
    throw new HttpError(`Gagal membuka tautan (${resp.status})`, 400);
  }
  const html = await readResponseTextWithLimit(resp, 2 * 1024 * 1024);

  const ogTitleMatch = html.match(/<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']/i)
    || html.match(/<title>([^<]+)<\/title>/i);
  const title = decodeHtmlEntities(ogTitleMatch ? ogTitleMatch[1] : '')
    .replace(/\s*\|\s*Spotify.*$/i, '')
    .replace(/\s*on Apple Music.*$/i, '')
    || (isSpotify ? 'Playlist Spotify' : 'Playlist Apple Music');

  const tracks = [];
  const seen = new Set();
  const pushTrack = (songTitle, artistName) => {
    const cleanTitle = decodeHtmlEntities(songTitle).slice(0, 140);
    const cleanArtist = decodeHtmlEntities(artistName).slice(0, 120);
    if (!cleanTitle) return;
    const key = `${cleanTitle.toLowerCase()}||${cleanArtist.toLowerCase()}`;
    if (!seen.has(key)) {
      seen.add(key);
      tracks.push({ title: cleanTitle, artist: cleanArtist });
    }
  };

  if (isSpotify) {
    try {
      const m = parsed.pathname.match(/\/(playlist|album|track)\/([A-Za-z0-9]{8,40})/);
      if (m) {
        const embedUrl = `https://open.spotify.com/embed/${m[1]}/${m[2]}`;
        const eresp = await fetchWithSafeRedirects(
          embedUrl,
          {
            headers: {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36'
            },
            signal: AbortSignal.timeout(12000)
          },
          { allowedHosts: EXTERNAL_PLAYLIST_HOSTS, allowHttp: false, maxRedirects: 2 }
        );
        if (eresp.ok) {
          const ehtml = await readResponseTextWithLimit(eresp, 2 * 1024 * 1024);
          const nextDataMatch = ehtml.match(/<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)<\/script>/i);
          if (nextDataMatch) {
            const data = JSON.parse(nextDataMatch[1]);
            const entity = data?.props?.pageProps?.state?.data?.entity;
            const list = entity?.trackList || entity?.tracks?.items || [];
            for (const row of list) {
              const tTitle = row?.title || row?.track?.name || row?.name;
              const tSub = row?.subtitle
                || (Array.isArray(row?.artists) ? row.artists.map((a) => a.name).join(', ') : '')
                || (Array.isArray(row?.track?.artists) ? row.track.artists.map((a) => a.name).join(', ') : '');
              pushTrack(tTitle, tSub);
            }
          }
        }
      }
    } catch (_) {}
  }

  if (tracks.length === 0) {
    const ldMatches = html.matchAll(/<script[^>]+type=["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi);
    for (const lm of ldMatches) {
      try {
        const parsedJson = JSON.parse(lm[1]);
        const list = Array.isArray(parsedJson?.track)
          ? parsedJson.track
          : (Array.isArray(parsedJson?.tracks) ? parsedJson.tracks : []);
        for (const item of list) {
          const artistObj = item?.byArtist;
          const artistStr = Array.isArray(artistObj)
            ? artistObj.map((a) => a?.name || '').filter(Boolean).join(', ')
            : (artistObj?.name || item?.artist || '');
          pushTrack(item?.name, artistStr);
        }
      } catch (_) {}
    }
  }

  if (isApple && tracks.length === 0) {
    const songMatches = html.matchAll(/"songName":"([^"]{2,120})","artistName":"([^"]{1,100})"/g);
    for (const sm of songMatches) {
      pushTrack(sm[1], sm[2]);
    }
    if (tracks.length === 0) {
      const altMatches = html.matchAll(/"name":"([^"]{2,120})","artistName":"([^"]{1,100})"/g);
      for (const am of altMatches) {
        pushTrack(am[1], am[2]);
      }
    }
  }

  return {
    success: true,
    platform: isSpotify ? 'spotify' : 'apple_music',
    title,
    url: parsed.toString(),
    total: tracks.length,
    tracks: tracks.slice(0, 60)
  };
}

router.get('/music/import-link', asyncHandler(async (req, res) => {
  const url = requireQuery(req.query.url, 'url');
  const data = await resolveExternalPlaylistMetadata(url);
  res.json(data);
}));

router.post('/music/import-link', asyncHandler(async (req, res) => {
  const url = requireQuery(req.body?.url || req.query.url, 'url');
  const data = await resolveExternalPlaylistMetadata(url);
  res.json(data);
}));

export default router;
