import fs from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { sanitizeApkUrl } from './app-update-store.js';

const DATA_DIR = path.resolve(process.cwd(), 'data');
const NOTIF_FILE = path.resolve(DATA_DIR, 'notifications.json');

const MAX_NOTIFICATIONS = 100;
const VALID_TYPES = new Set(['update', 'announcement', 'info', 'room']);

let cachedNotifications = null;
const sseClients = new Set();

function stripControls(val, maxLen) {
  return String(val || '')
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
    .trim()
    .slice(0, maxLen);
}

function normalizeItem(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const id = stripControls(raw.id, 64);
  const title = stripControls(raw.title, 120);
  if (!id || !title) return null;

  const type = VALID_TYPES.has(raw.type) ? raw.type : 'announcement';
  const body = stripControls(raw.body, 1000);
  const version = stripControls(raw.version, 32);
  const buildNum = Number(raw.buildCode);
  const buildCode = Number.isInteger(buildNum) && buildNum >= 1 && buildNum <= 999999 ? buildNum : null;
  const roomCode = stripControls(raw.roomCode, 16).toUpperCase();

  let apkUrl = '';
  if (raw.apkUrl) {
    try {
      apkUrl = sanitizeApkUrl(raw.apkUrl);
    } catch {
      apkUrl = '';
    }
  }

  const createdAtMs = Number.isFinite(Number(raw.createdAtMs)) && Number(raw.createdAtMs) > 0
    ? Math.floor(Number(raw.createdAtMs))
    : Date.now();

  const createdAt = stripControls(raw.createdAt, 64) || new Date(createdAtMs).toISOString();

  return {
    id,
    type,
    title,
    body,
    version,
    buildCode,
    apkUrl,
    roomCode,
    meta: raw.meta && typeof raw.meta === 'object' && !Array.isArray(raw.meta) ? raw.meta : null,
    createdAt,
    createdAtMs
  };
}

function readFromDisk() {
  if (cachedNotifications) return cachedNotifications;
  try {
    if (fs.existsSync(NOTIF_FILE)) {
      const parsed = JSON.parse(fs.readFileSync(NOTIF_FILE, 'utf8'));
      const list = Array.isArray(parsed) ? parsed : (Array.isArray(parsed?.notifications) ? parsed.notifications : []);
      cachedNotifications = list
        .map(normalizeItem)
        .filter(Boolean)
        .sort((a, b) => b.createdAtMs - a.createdAtMs)
        .slice(0, MAX_NOTIFICATIONS);
      return cachedNotifications;
    }
  } catch {
    // Fallback to empty feed
  }
  cachedNotifications = [];
  return cachedNotifications;
}

function persistToDisk(list) {
  cachedNotifications = list.slice(0, MAX_NOTIFICATIONS);
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true, mode: 0o700 });
    const tmp = `${NOTIF_FILE}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(cachedNotifications, null, 2), { encoding: 'utf8', mode: 0o600 });
    fs.renameSync(tmp, NOTIF_FILE);
    try { fs.chmodSync(NOTIF_FILE, 0o600); } catch {}
  } catch (err) {
    console.warn(`[notification-store] persist skipped: ${err.message}`);
  }
  return cachedNotifications;
}

const keepAliveTimer = setInterval(() => {
  if (sseClients.size === 0) return;
  for (const res of sseClients) {
    try {
      res.write(': keepalive\n\n');
    } catch {
      sseClients.delete(res);
    }
  }
}, 25000);
if (typeof keepAliveTimer.unref === 'function') {
  keepAliveTimer.unref();
}

export function addSseClient(res) {
  sseClients.add(res);
  const cleanup = () => {
    sseClients.delete(res);
  };
  res.on('close', cleanup);
  res.on('error', cleanup);
  return cleanup;
}

export function broadcastSse(eventName, payload) {
  const serialized = `event: ${eventName}\ndata: ${JSON.stringify(payload)}\n\n`;
  for (const res of sseClients) {
    try {
      res.write(serialized);
    } catch {
      sseClients.delete(res);
    }
  }
}

export function publishNotification(input = {}) {
  const title = stripControls(input.title, 120);
  if (!title) {
    throw new Error('Judul notifikasi wajib diisi');
  }
  const body = stripControls(input.body, 1000);
  const type = VALID_TYPES.has(input.type) ? input.type : 'announcement';
  const version = stripControls(input.version, 32);
  const buildNum = Number(input.buildCode);
  const buildCode = Number.isInteger(buildNum) && buildNum >= 1 && buildNum <= 999999 ? buildNum : null;
  const roomCode = stripControls(input.roomCode, 16).toUpperCase();
  const apkUrl = input.apkUrl ? sanitizeApkUrl(input.apkUrl) : '';

  const now = Date.now();
  const item = {
    id: `ntf_${randomBytes(8).toString('hex')}`,
    type,
    title,
    body,
    version,
    buildCode,
    apkUrl,
    roomCode,
    meta: input.meta && typeof input.meta === 'object' && !Array.isArray(input.meta) ? input.meta : null,
    createdAt: new Date(now).toISOString(),
    createdAtMs: now
  };

  const current = readFromDisk();
  const next = [item, ...current].slice(0, MAX_NOTIFICATIONS);
  persistToDisk(next);
  broadcastSse('notification', item);
  return { ...item };
}

export function listNotifications({ sinceMs = 0, limit = 30 } = {}) {
  const safeSince = Number.isFinite(Number(sinceMs)) ? Math.max(0, Number(sinceMs)) : 0;
  const safeLimit = Math.max(1, Math.min(100, Math.floor(Number(limit) || 30)));
  const current = readFromDisk();
  return current
    .filter((item) => item.createdAtMs > safeSince)
    .slice(0, safeLimit)
    .map((item) => ({ ...item }));
}

export function deleteNotification(id) {
  const cleanId = stripControls(id, 64);
  if (!cleanId) return false;
  const current = readFromDisk();
  const next = current.filter((item) => item.id !== cleanId);
  if (next.length === current.length) return false;
  persistToDisk(next);
  broadcastSse('notification_deleted', { id: cleanId });
  return true;
}

export function getSseClientCount() {
  return sseClients.size;
}
