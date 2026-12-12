import { randomBytes } from 'node:crypto';
import {
  readJsonStoreSync,
  writeJsonStoreSync,
  registerStoreMeta,
  sanitizePlainObject
} from './db.js';

const USERS_FILE = 'users.json';

const USERNAME_RE = /^[a-z0-9_]{3,24}$/;
const RESERVED_USERNAMES = new Set(['admin', 'archys', 'auvalys', 'root', 'system', 'support', 'official', 'moderator']);
const PC_PAIR_TTL_MS = 10 * 60 * 1000;
const pcSyncPairs = new Map();

let storeCache = null;

function stripControls(val, maxLen) {
  return String(val || '')
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
    .trim()
    .slice(0, maxLen);
}

export function normalizeUsername(raw) {
  const cleaned = String(raw || '').trim().replace(/^@+/, '').toLowerCase();
  return cleaned;
}

export function validateUsernameFormat(raw) {
  const normalized = normalizeUsername(raw);
  if (!normalized) {
    return { valid: false, normalized: '', reason: 'Username tidak boleh kosong' };
  }
  if (normalized.length < 3) {
    return { valid: false, normalized, reason: 'Minimal 3 karakter' };
  }
  if (normalized.length > 24) {
    return { valid: false, normalized, reason: 'Maksimal 24 karakter' };
  }
  if (!USERNAME_RE.test(normalized)) {
    return { valid: false, normalized, reason: 'Hanya huruf kecil, angka, dan _' };
  }
  if (RESERVED_USERNAMES.has(normalized)) {
    return { valid: false, normalized, reason: 'Username tidak tersedia' };
  }
  return { valid: true, normalized, reason: '' };
}

export function sanitizePictureValue(raw, fallback = '') {
  if (raw === undefined) return fallback;
  const val = String(raw || '').trim();
  if (!val || val === 'none' || val === 'default') return '';
  if (/^preset:[a-z0-9_-]{1,24}$/i.test(val)) {
    return val.toLowerCase();
  }
  if (val.startsWith('data:image/')) {
    if (val.length > 180000) {
      throw new Error('Ukuran gambar profil terlalu besar (maks 130 KB)');
    }
    if (!/^data:image\/(png|jpeg|jpg|webp);base64,[A-Za-z0-9+/=]+$/i.test(val)) {
      throw new Error('Format foto profil tidak valid');
    }
    return val;
  }
  if (val.length > 500) {
    throw new Error('URL foto profil terlalu panjang');
  }
  try {
    const parsed = new URL(val);
    if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
      throw new Error('URL foto profil tidak valid');
    }
    if (parsed.username || parsed.password) {
      throw new Error('URL foto profil tidak valid');
    }
    return parsed.toString();
  } catch {
    throw new Error('URL foto profil tidak valid');
  }
}

function ensureLoaded() {
  if (storeCache) return storeCache;
  storeCache = readJsonStoreSync(
    USERS_FILE,
    () => ({ users: {} }),
    (raw) => (raw && typeof raw === 'object' && raw.users && typeof raw.users === 'object' && !Array.isArray(raw.users)
      ? { users: raw.users }
      : null)
  );
  return storeCache;
}

function persist() {
  try {
    writeJsonStoreSync(USERS_FILE, storeCache);
  } catch (err) {
    console.warn(`[user-store] persist skipped: ${err.message}`);
  }
}

registerStoreMeta('users', {
  filename: USERS_FILE,
  count: () => Object.keys(ensureLoaded().users || {}).length,
  flush: () => {
    if (storeCache) persist();
  },
  exportSafe: () => {
    const st = ensureLoaded();
    return Object.values(st.users || {}).map((u) => ({
      id: u?.id || '',
      name: u?.name || '',
      username: u?.username || '',
      createdAt: u?.createdAt || null,
      lastLoginAt: u?.lastLoginAt || null
    }));
  }
});

export function isUsernameAvailable(raw, excludeUserId = null) {
  const check = validateUsernameFormat(raw);
  if (!check.valid) {
    return { valid: false, available: false, username: check.normalized, reason: check.reason };
  }
  const store = ensureLoaded();
  const taken = Object.values(store.users).some((u) => {
    if (!u || typeof u !== 'object') return false;
    if (excludeUserId && String(u.id) === String(excludeUserId)) return false;
    return normalizeUsername(u.username || '') === check.normalized;
  });
  return {
    valid: true,
    available: !taken,
    username: check.normalized,
    reason: taken ? 'Sudah dipakai pengguna lain' : ''
  };
}

export function upsertUserProfile(profile) {
  const store = ensureLoaded();
  const id = String(profile.id || '').trim();
  if (!id) throw new Error('user id required');
  const existing = store.users[id] || {};
  const now = new Date().toISOString();

  let username = normalizeUsername(existing.username || '');
  if (profile.username !== undefined) {
    const avail = isUsernameAvailable(profile.username, id);
    if (avail.valid && avail.available) {
      username = avail.username;
    }
  }

  let picture = existing.picture || '';
  if (profile.picture !== undefined) {
    try {
      picture = sanitizePictureValue(profile.picture, existing.picture || '');
    } catch {
      picture = existing.picture || '';
    }
  }

  const next = {
    id,
    email: stripControls(profile.email || existing.email || '', 180),
    name: stripControls(profile.name || existing.name || 'Archys Listener', 120) || 'Archys Listener',
    username,
    picture,
    showStatsInProfile: existing.showStatsInProfile !== undefined ? Boolean(existing.showStatsInProfile) : true,
    createdAt: existing.createdAt || now,
    lastLoginAt: now,
    library: existing.library || {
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
  };
  store.users[id] = next;
  persist();
  return next;
}

export function updateUserProfile(id, patch = {}) {
  const store = ensureLoaded();
  const user = store.users[String(id)];
  if (!user) return null;

  if (patch.name !== undefined) {
    const cleanName = stripControls(patch.name, 80);
    if (!cleanName) {
      throw new Error('Nama tampilan tidak boleh kosong');
    }
    user.name = cleanName;
  }

  if (patch.username !== undefined) {
    const avail = isUsernameAvailable(patch.username, id);
    if (!avail.valid) {
      throw new Error(avail.reason || 'Format username tidak valid');
    }
    if (!avail.available) {
      throw new Error('Username sudah digunakan');
    }
    user.username = avail.username;
  }

  if (patch.picture !== undefined) {
    user.picture = sanitizePictureValue(patch.picture, user.picture || '');
  }

  if (patch.showStatsInProfile !== undefined) {
    user.showStatsInProfile = Boolean(patch.showStatsInProfile);
  }

  store.users[String(id)] = user;
  persist();
  return user;
}

export function deleteUserAccount(id) {
  const store = ensureLoaded();
  const key = String(id || '').trim();
  if (!key || !store.users[key]) return false;
  delete store.users[key];
  persist();
  return true;
}

export function getUserById(id) {
  const store = ensureLoaded();
  return store.users[String(id)] || null;
}

export function findUserByIdentifier(identifier) {
  const raw = String(identifier || '').trim();
  if (!raw) return null;
  const store = ensureLoaded();
  if (store.users[raw]) return store.users[raw];
  const norm = normalizeUsername(raw);
  if (!norm) return null;
  return Object.values(store.users).find(
    (u) => u && typeof u === 'object' && normalizeUsername(u.username || '') === norm
  ) || null;
}

export function getPublicUserProfile(identifier) {
  const user = findUserByIdentifier(identifier);
  if (!user) return null;

  const showStats = user.showStatsInProfile !== false;
  const lib = user.library || {};
  const streak = lib.streakData || {};
  const recentlyPlayed = Array.isArray(lib.recentlyPlayed) ? lib.recentlyPlayed : [];
  const playCounts = lib.playCounts && typeof lib.playCounts === 'object' ? lib.playCounts : {};

  let totalPlays = Object.values(playCounts).reduce((sum, item) => {
    const c = Number(item?.count ?? item ?? 0);
    return sum + (Number.isFinite(c) && c > 0 ? Math.floor(c) : 0);
  }, 0);
  if (totalPlays === 0 && recentlyPlayed.length > 0) {
    totalPlays = recentlyPlayed.length;
  }

  const totalListeningSeconds = Math.max(0, Number(streak.totalListeningSeconds) || (recentlyPlayed.length * 180));

  const trackEntries = Object.values(playCounts)
    .filter((entry) => entry && typeof entry === 'object' && entry.title)
    .sort((a, b) => (Number(b.count) || 0) - (Number(a.count) || 0))
    .slice(0, 5)
    .map((entry) => {
      const count = Math.max(1, Number(entry.count) || 1);
      return {
        id: String(entry.id || '').slice(0, 64),
        title: stripControls(entry.title, 120),
        artist: stripControls(entry.artist, 100),
        thumbnailUrl: typeof entry.thumbnailUrl === 'string' ? entry.thumbnailUrl.slice(0, 500) : '',
        plays: count,
        playCount: count
      };
    });

  if (trackEntries.length === 0 && recentlyPlayed.length > 0) {
    const seen = new Set();
    for (const item of recentlyPlayed) {
      if (!item || typeof item !== 'object' || !item.title) continue;
      const tid = String(item.id || item.videoId || item.title).slice(0, 64);
      if (seen.has(tid)) continue;
      seen.add(tid);
      const thumb = item.thumbnailUrl || (Array.isArray(item.thumbnails) && item.thumbnails[0]?.url) || '';
      const artist = item.artist || (Array.isArray(item.artists) && item.artists.map((a) => a?.name).filter(Boolean).join(', ')) || 'Artis';
      const count = Math.max(1, Number(playCounts[tid]?.count ?? playCounts[tid] ?? 1) || 1);
      trackEntries.push({
        id: tid,
        title: stripControls(item.title, 120),
        artist: stripControls(artist, 100),
        thumbnailUrl: typeof thumb === 'string' ? thumb.slice(0, 500) : '',
        plays: count,
        playCount: count
      });
      if (trackEntries.length >= 5) break;
    }
  }

  const artistMap = new Map();
  for (const t of trackEntries) {
    const primaryArtist = (t.artist || '').split(',')[0].trim();
    if (!primaryArtist || primaryArtist === 'Artis') continue;
    const prev = artistMap.get(primaryArtist) || { id: primaryArtist, name: primaryArtist, thumbnailUrl: t.thumbnailUrl || '', plays: 0, playCount: 0 };
    const pCount = t.plays || t.playCount || 1;
    prev.plays += pCount;
    prev.playCount += pCount;
    if (!prev.thumbnailUrl && t.thumbnailUrl) prev.thumbnailUrl = t.thumbnailUrl;
    artistMap.set(primaryArtist, prev);
  }
  const topArtists = Array.from(artistMap.values())
    .sort((a, b) => b.plays - a.plays)
    .slice(0, 5);

  const streakDays = Math.max(0, Number(streak.currentStreak) || (recentlyPlayed.length > 0 ? 1 : 0));
  const last30Minutes = Math.max(0, Math.round(totalListeningSeconds / 60));

  return {
    id: user.id,
    name: user.name || 'Archys Listener',
    username: user.username || '',
    picture: user.picture || '',
    createdAt: user.createdAt || null,
    showStatsInProfile: showStats,
    stats: showStats ? {
      streakDays,
      currentStreak: streakDays,
      longestStreak: Math.max(0, Number(streak.longestStreak) || (recentlyPlayed.length > 0 ? 1 : 0)),
      totalActiveDays: Math.max(0, Number(streak.totalActiveDays) || (recentlyPlayed.length > 0 ? 1 : 0)),
      last30Minutes,
      totalMinutes: last30Minutes,
      totalListeningMinutes: last30Minutes,
      totalPlays,
      topTracks: trackEntries,
      topArtists
    } : null
  };
}

export function getUserStats() {
  const store = ensureLoaded();
  return { totalUsers: Object.keys(store.users).length };
}

export function getAdminUserSummary(limit = 50) {
  const store = ensureLoaded();
  const safeLimit = Math.max(1, Math.min(200, Math.floor(Number(limit) || 50)));
  return Object.values(store.users)
    .filter((u) => u && typeof u === 'object')
    .sort((a, b) => String(b.lastLoginAt || '').localeCompare(String(a.lastLoginAt || '')))
    .slice(0, safeLimit)
    .map((u) => {
      const lib = u.library || {};
      return {
        id: String(u.id || '').slice(0, 64),
        name: String(u.name || 'Archys Listener').slice(0, 80),
        username: String(u.username || '').slice(0, 32),
        email: String(u.email || '').slice(0, 120),
        createdAt: u.createdAt || null,
        lastLoginAt: u.lastLoginAt || null,
        likedSongsCount: Array.isArray(lib.likedSongs) ? lib.likedSongs.length : 0,
        playlistsCount: Array.isArray(lib.playlists) ? lib.playlists.length : 0,
        followedArtistsCount: Array.isArray(lib.followedArtists) ? lib.followedArtists.length : 0
      };
    });
}

function sanitizeArray(val, maxItems = 250) {
  if (!Array.isArray(val)) return [];
  const out = [];
  for (const item of val) {
    if (!item || typeof item !== 'object' || Array.isArray(item)) continue;
    const clean = sanitizePlainObject(item, 5);
    if (!clean || typeof clean !== 'object') continue;
    if (JSON.stringify(clean).length > 16384) continue;
    out.push(clean);
    if (out.length >= maxItems) break;
  }
  return out;
}

function sanitizePlayCounts(val) {
  if (!val || typeof val !== 'object' || Array.isArray(val)) return {};
  const out = {};
  let count = 0;
  for (const [key, entry] of Object.entries(val)) {
    const cleanKey = stripControls(key, 64);
    if (!cleanKey) continue;
    if (typeof entry === 'number') {
      out[cleanKey] = { id: cleanKey, count: Math.max(0, Math.min(1000000, Math.floor(entry))) };
    } else if (entry && typeof entry === 'object' && !Array.isArray(entry)) {
      out[cleanKey] = {
        id: cleanKey,
        title: stripControls(entry.title, 120),
        artist: stripControls(entry.artist, 100),
        thumbnailUrl: typeof entry.thumbnailUrl === 'string' ? entry.thumbnailUrl.slice(0, 500) : '',
        count: Math.max(0, Math.min(1000000, Math.floor(Number(entry.count) || 1)))
      };
    }
    count += 1;
    if (count >= 300) break;
  }
  return out;
}

function sanitizeStreakData(val) {
  if (!val || typeof val !== 'object' || Array.isArray(val)) return null;
  return {
    currentStreak: Math.max(0, Math.min(36500, Math.floor(Number(val.currentStreak) || 0))),
    longestStreak: Math.max(0, Math.min(36500, Math.floor(Number(val.longestStreak) || 0))),
    totalActiveDays: Math.max(0, Math.min(36500, Math.floor(Number(val.totalActiveDays) || 0))),
    totalListeningSeconds: Math.max(0, Math.min(315360000, Math.floor(Number(val.totalListeningSeconds) || 0))),
    lastStreakDate: typeof val.lastStreakDate === 'string' ? val.lastStreakDate.slice(0, 20) : ''
  };
}

export function updateUserLibrary(id, payload = {}) {
  const store = ensureLoaded();
  const user = store.users[String(id)];
  if (!user) return null;

  const current = user.library || {};
  const nextLibrary = {
    likedSongs: payload.likedSongs !== undefined ? sanitizeArray(payload.likedSongs, 500) : (current.likedSongs || []),
    playlists: payload.playlists !== undefined ? sanitizeArray(payload.playlists, 100) : (current.playlists || []),
    followedArtists: payload.followedArtists !== undefined ? sanitizeArray(payload.followedArtists, 200) : (current.followedArtists || []),
    savedAlbums: payload.savedAlbums !== undefined ? sanitizeArray(payload.savedAlbums, 200) : (current.savedAlbums || []),
    savedPlaylists: payload.savedPlaylists !== undefined ? sanitizeArray(payload.savedPlaylists, 200) : (current.savedPlaylists || []),
    pinnedSpeedDial: payload.pinnedSpeedDial !== undefined ? sanitizeArray(payload.pinnedSpeedDial, 30) : (current.pinnedSpeedDial || []),
    recentlyPlayed: payload.recentlyPlayed !== undefined ? sanitizeArray(payload.recentlyPlayed, 80) : (current.recentlyPlayed || []),
    playCounts: payload.playCounts !== undefined ? sanitizePlayCounts(payload.playCounts) : (current.playCounts || {}),
    streakData: payload.streakData !== undefined ? sanitizeStreakData(payload.streakData) : (current.streakData || null),
    updatedAt: new Date().toISOString()
  };

  user.library = nextLibrary;
  store.users[String(id)] = user;
  persist();
  return nextLibrary;
}

function prunePcSyncPairs(now = Date.now()) {
  for (const [code, pair] of pcSyncPairs.entries()) {
    if (now > pair.expiresAtMs) pcSyncPairs.delete(code);
  }
}

function generatePairCode() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = randomBytes(6);
  let out = '';
  for (let i = 0; i < 6; i += 1) {
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}

export function createPcSyncPair(userId) {
  prunePcSyncPairs();
  let code = generatePairCode();
  while (pcSyncPairs.has(code)) code = generatePairCode();
  const now = Date.now();
  const expiresAtMs = now + PC_PAIR_TTL_MS;
  const entry = {
    code,
    ownerUserId: String(userId || ''),
    status: 'pending',
    linkedUser: null,
    createdAtMs: now,
    expiresAtMs
  };
  pcSyncPairs.set(code, entry);
  return {
    code,
    qrUri: `archys://sync?code=${code}`,
    qrPayload: `archys://sync?code=${code}`,
    status: entry.status,
    claimed: false,
    expiresAt: new Date(expiresAtMs).toISOString()
  };
}

export function getPcSyncPair(code) {
  prunePcSyncPairs();
  const clean = String(code || '').trim().toUpperCase();
  const pair = pcSyncPairs.get(clean);
  if (!pair) return null;
  return {
    code: pair.code,
    qrUri: `archys://sync?code=${pair.code}`,
    qrPayload: `archys://sync?code=${pair.code}`,
    status: pair.status,
    claimed: pair.status === 'linked',
    linkedUser: pair.linkedUser,
    expiresAt: new Date(pair.expiresAtMs).toISOString()
  };
}

export function completePcSyncPair(code, user) {
  prunePcSyncPairs();
  const clean = String(code || '').trim().toUpperCase();
  const pair = pcSyncPairs.get(clean);
  if (!pair) return null;
  pair.status = 'linked';
  pair.linkedUser = {
    id: user.id,
    name: user.name || 'Archys Listener',
    username: user.username || '',
    picture: user.picture || ''
  };
  return {
    code: pair.code,
    qrUri: `archys://sync?code=${pair.code}`,
    qrPayload: `archys://sync?code=${pair.code}`,
    status: pair.status,
    claimed: true,
    linkedUser: pair.linkedUser,
    expiresAt: new Date(pair.expiresAtMs).toISOString()
  };
}

