import fs from 'node:fs';
import path from 'node:path';

const DATA_DIR = path.resolve(process.cwd(), 'data');
const UPDATE_FILE = path.resolve(DATA_DIR, 'app-update.json');

const MAX_CLIENTS = 5000;
const CLIENT_TTL_MS = 24 * 60 * 60 * 1000;
const ACTIVE_WINDOW_MS = 15 * 60 * 1000;

const SEMVER_RE = /^\d+\.\d+\.\d+(?:[-+][A-Za-z0-9.-]+)?$/;
const CLIENT_ID_RE = /^[A-Za-z0-9_-]{4,64}$/;
const SHORT_TOKEN_RE = /^[A-Za-z0-9._-]{1,32}$/;

const DEFAULT_UPDATE = Object.freeze({
  latestVersion: '5.0.0',
  latestBuildCode: 500,
  apkUrl: '',
  title: 'Archys Music 5.0.0',
  message: '',
  forceUpdate: false,
  announcementEnabled: false,
  announcementTitle: '',
  announcementMessage: '',
  updatedAt: null
});

let cachedUpdate = null;
const clientHeartbeats = new Map();

function stripControls(val, maxLen) {
  return String(val || '')
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
    .trim()
    .slice(0, maxLen);
}

function isBlockedHostname(hostname) {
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

  if (
    host.startsWith('fe80:')
    || host.startsWith('fc')
    || host.startsWith('fd')
    || host.startsWith('::ffff:')
  ) {
    return true;
  }
  return false;
}

export function sanitizeApkUrl(rawUrl) {
  const trimmed = String(rawUrl || '').trim();
  if (!trimmed) return '';
  if (trimmed.length > 600) {
    throw new Error('URL APK maksimal 600 karakter');
  }
  if (/[\s\u0000-\u001f\u007f]/.test(trimmed)) {
    throw new Error('URL APK tidak boleh mengandung spasi atau karakter kontrol');
  }
  let parsed;
  try {
    parsed = new URL(trimmed);
  } catch {
    throw new Error('Format URL APK tidak valid (gunakan http:// atau https://)');
  }
  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    throw new Error('URL APK hanya boleh memakai protokol https:// atau http://');
  }
  if (parsed.username || parsed.password) {
    throw new Error('URL APK tidak boleh menyematkan kredensial');
  }
  if (!parsed.hostname || isBlockedHostname(parsed.hostname)) {
    throw new Error('Host URL APK tidak diizinkan (localhost/IP privat diblokir)');
  }
  if (parsed.port) {
    const p = Number(parsed.port);
    if (!Number.isInteger(p) || p < 1 || p > 65535) {
      throw new Error('Port URL APK di luar rentang valid');
    }
  }
  return parsed.toString();
}

function normalizeUpdatePayload(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    return { ...DEFAULT_UPDATE };
  }
  const verRaw = stripControls(raw.latestVersion || DEFAULT_UPDATE.latestVersion, 32);
  const latestVersion = SEMVER_RE.test(verRaw) ? verRaw : DEFAULT_UPDATE.latestVersion;
  const codeNum = Number(raw.latestBuildCode);
  const latestBuildCode = Number.isInteger(codeNum) && codeNum >= 1 && codeNum <= 999999
    ? codeNum
    : DEFAULT_UPDATE.latestBuildCode;

  let apkUrl = '';
  if (raw.apkUrl) {
    try {
      apkUrl = sanitizeApkUrl(raw.apkUrl);
    } catch {
      apkUrl = '';
    }
  }

  return {
    latestVersion,
    latestBuildCode,
    apkUrl,
    title: stripControls(raw.title || `Archys Music ${latestVersion}`, 120) || `Archys Music ${latestVersion}`,
    message: stripControls(raw.message || '', 1200),
    forceUpdate: Boolean(raw.forceUpdate),
    announcementEnabled: Boolean(raw.announcementEnabled),
    announcementTitle: stripControls(raw.announcementTitle || '', 120),
    announcementMessage: stripControls(raw.announcementMessage || '', 1200),
    updatedAt: raw.updatedAt ? stripControls(raw.updatedAt, 64) : null
  };
}

function readFromDisk() {
  if (cachedUpdate) return cachedUpdate;
  try {
    if (fs.existsSync(UPDATE_FILE)) {
      const parsed = JSON.parse(fs.readFileSync(UPDATE_FILE, 'utf8'));
      cachedUpdate = normalizeUpdatePayload(parsed);
      return cachedUpdate;
    }
  } catch {
    // Fallback to clean state
  }
  cachedUpdate = { ...DEFAULT_UPDATE };
  return cachedUpdate;
}

function persistToDisk(next) {
  cachedUpdate = next;
  fs.mkdirSync(DATA_DIR, { recursive: true, mode: 0o700 });
  const tmp = `${UPDATE_FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify(next, null, 2), { encoding: 'utf8', mode: 0o600 });
  fs.renameSync(tmp, UPDATE_FILE);
  try { fs.chmodSync(UPDATE_FILE, 0o600); } catch {}
  return next;
}

export function getAppUpdateConfig() {
  return { ...readFromDisk() };
}

export function setAppUpdateConfig(body = {}) {
  const latestVersion = stripControls(body.latestVersion, 32);
  if (!latestVersion || !SEMVER_RE.test(latestVersion)) {
    throw new Error('Versi harus berformat semver, contoh: 5.0.1');
  }
  const codeNum = Number(body.latestBuildCode);
  if (!Number.isInteger(codeNum) || codeNum < 1 || codeNum > 999999) {
    throw new Error('Build code harus berupa bilangan bulat 1 - 999999');
  }
  const apkUrl = sanitizeApkUrl(body.apkUrl || '');
  const next = {
    latestVersion,
    latestBuildCode: codeNum,
    apkUrl,
    title: stripControls(body.title, 120) || `Archys Music ${latestVersion}`,
    message: stripControls(body.message, 1200),
    forceUpdate: Boolean(body.forceUpdate),
    announcementEnabled: Boolean(body.announcementEnabled),
    announcementTitle: stripControls(body.announcementTitle, 120),
    announcementMessage: stripControls(body.announcementMessage, 1200),
    updatedAt: new Date().toISOString()
  };
  return { ...persistToDisk(next) };
}

export function resetAppUpdateConfig() {
  const next = {
    ...DEFAULT_UPDATE,
    updatedAt: new Date().toISOString()
  };
  return { ...persistToDisk(next) };
}

function pruneClients(now = Date.now()) {
  for (const [id, entry] of clientHeartbeats.entries()) {
    if (now - entry.lastSeenMs > CLIENT_TTL_MS) {
      clientHeartbeats.delete(id);
    }
  }
  while (clientHeartbeats.size >= MAX_CLIENTS) {
    let oldestKey = null;
    let oldestMs = Infinity;
    for (const [id, entry] of clientHeartbeats.entries()) {
      if (entry.lastSeenMs < oldestMs) {
        oldestMs = entry.lastSeenMs;
        oldestKey = id;
      }
    }
    if (!oldestKey) break;
    clientHeartbeats.delete(oldestKey);
  }
}

export function recordClientHeartbeat(payload = {}) {
  const rawId = stripControls(payload.clientId, 64);
  if (!rawId || !CLIENT_ID_RE.test(rawId)) return false;

  const now = Date.now();
  pruneClients(now);

  const ver = stripControls(payload.appVersion, 32);
  const buildCodeNum = Number(payload.buildCode);
  const icon = stripControls(payload.iconKey, 32);
  const platform = stripControls(payload.platform, 24);
  const theme = stripControls(payload.theme, 24);

  clientHeartbeats.set(rawId, {
    lastSeenMs: now,
    appVersion: SHORT_TOKEN_RE.test(ver) ? ver : '5.0.0',
    buildCode: Number.isInteger(buildCodeNum) && buildCodeNum > 0 && buildCodeNum < 9999999
      ? buildCodeNum
      : 500,
    iconKey: SHORT_TOKEN_RE.test(icon) ? icon : 'malam',
    platform: SHORT_TOKEN_RE.test(platform) ? platform : 'android',
    theme: SHORT_TOKEN_RE.test(theme) ? theme : 'system'
  });
  return true;
}

export function getClientStats() {
  const now = Date.now();
  pruneClients(now);

  let active15m = 0;
  const byVersion = {};
  const byIcon = {};
  const byPlatform = {};

  for (const entry of clientHeartbeats.values()) {
    if (now - entry.lastSeenMs <= ACTIVE_WINDOW_MS) {
      active15m += 1;
    }
    byVersion[entry.appVersion] = (byVersion[entry.appVersion] || 0) + 1;
    byIcon[entry.iconKey] = (byIcon[entry.iconKey] || 0) + 1;
    byPlatform[entry.platform] = (byPlatform[entry.platform] || 0) + 1;
  }

  return {
    active15m,
    total24h: clientHeartbeats.size,
    byVersion,
    byIcon,
    byPlatform
  };
}
