import fs from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';

const DEFAULT_DATA_DIR = process.env.DATA_DIR
  ? path.resolve(process.cwd(), process.env.DATA_DIR)
  : path.resolve(process.cwd(), 'data');

const FORBIDDEN_KEYS = new Set(['__proto__', 'constructor', 'prototype']);
const CONTROL_RE = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g;

const registeredStores = new Map();

export function getDataDir() {
  return DEFAULT_DATA_DIR;
}

export function resolveStoreFile(filename) {
  const clean = path.basename(String(filename || '').trim());
  if (!clean || clean.includes('..') || !/^[a-zA-Z0-9._-]+$/.test(clean)) {
    throw new Error(`Invalid store filename: ${filename}`);
  }
  const dir = getDataDir();
  const resolved = path.resolve(dir, clean);
  if (!resolved.startsWith(dir + path.sep) && resolved !== dir) {
    throw new Error('Store path escapes data directory');
  }
  return resolved;
}

export function stripControlChars(val, maxLen = 500, { preserveNewlines = false } = {}) {
  let str = String(val ?? '');
  if (preserveNewlines) {
    str = str.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g, '');
  } else {
    str = str.replace(/[\u0000-\u001F\u007F\u202A-\u202E\u2066-\u2069]/g, ' ');
  }
  return str.trim().slice(0, maxLen);
}

export function sanitizePlainObject(value, maxDepth = 6, depth = 0) {
  if (depth > maxDepth) return undefined;
  if (value === null || value === undefined) return value;
  if (typeof value === 'string') {
    return value.replace(CONTROL_RE, '');
  }
  if (typeof value === 'number') {
    return Number.isFinite(value) ? value : 0;
  }
  if (typeof value === 'boolean') return value;
  if (Array.isArray(value)) {
    const arr = [];
    for (let i = 0; i < Math.min(value.length, 500); i += 1) {
      const cleaned = sanitizePlainObject(value[i], maxDepth, depth + 1);
      if (cleaned !== undefined) arr.push(cleaned);
    }
    return arr;
  }
  if (typeof value === 'object') {
    const out = {};
    for (const key of Object.keys(value)) {
      if (FORBIDDEN_KEYS.has(key)) continue;
      const cleanKey = String(key).replace(CONTROL_RE, '').slice(0, 120);
      if (!cleanKey) continue;
      const cleaned = sanitizePlainObject(value[key], maxDepth, depth + 1);
      if (cleaned !== undefined) out[cleanKey] = cleaned;
    }
    return out;
  }
  return undefined;
}

export function ensureDataDirSync() {
  const dir = getDataDir();
  fs.mkdirSync(dir, { recursive: true, mode: 0o700 });
  try { fs.chmodSync(dir, 0o700); } catch {}
  return dir;
}

export function readJsonStoreSync(filename, fallbackFactory, validator = null) {
  const filePath = resolveStoreFile(filename);
  const bakPath = `${filePath}.bak`;

  const tryParse = (target) => {
    if (!fs.existsSync(target)) return { ok: false, data: null };
    const raw = fs.readFileSync(target, 'utf8');
    if (!raw || !raw.trim()) return { ok: false, data: null };
    const parsed = JSON.parse(raw);
    const clean = sanitizePlainObject(parsed, 8);
    if (validator) {
      const normalized = validator(clean);
      if (normalized !== null && normalized !== undefined) {
        return { ok: true, data: normalized };
      }
      return { ok: false, data: null };
    }
    return { ok: true, data: clean };
  };

  try {
    const primary = tryParse(filePath);
    if (primary.ok) return primary.data;
  } catch (err) {
    console.warn(`[db] primary read failed for ${filename}, trying backup: ${err.message}`);
  }

  try {
    const backup = tryParse(bakPath);
    if (backup.ok) {
      console.warn(`[db] recovered ${filename} from .bak snapshot`);
      try {
        writeJsonStoreSync(filename, backup.data);
      } catch {}
      return backup.data;
    }
  } catch (err) {
    console.warn(`[db] backup read failed for ${filename}: ${err.message}`);
  }

  return typeof fallbackFactory === 'function' ? fallbackFactory() : fallbackFactory;
}

export function writeJsonStoreSync(filename, data) {
  const filePath = resolveStoreFile(filename);
  const bakPath = `${filePath}.bak`;
  ensureDataDirSync();

  const payload = `${JSON.stringify(data, null, 2)}\n`;
  const tmpPath = `${filePath}.tmp.${process.pid}.${randomBytes(4).toString('hex')}`;

  const fd = fs.openSync(tmpPath, 'w', 0o600);
  try {
    fs.writeFileSync(fd, payload, 'utf8');
    try { fs.fsyncSync(fd); } catch {}
  } finally {
    fs.closeSync(fd);
  }

  if (fs.existsSync(filePath)) {
    try {
      fs.copyFileSync(filePath, bakPath);
      try { fs.chmodSync(bakPath, 0o600); } catch {}
    } catch {}
  }

  fs.renameSync(tmpPath, filePath);
  try { fs.chmodSync(filePath, 0o600); } catch {}
  return true;
}

export function registerStoreMeta(name, descriptor) {
  registeredStores.set(name, descriptor);
}

export function flushAllStores() {
  for (const [name, desc] of registeredStores.entries()) {
    try {
      if (typeof desc.flush === 'function') {
        desc.flush();
      }
    } catch (err) {
      console.warn(`[db] flush failed for ${name}: ${err.message}`);
    }
  }
}

export function getDatabaseHealth() {
  const stores = [];
  for (const [name, desc] of registeredStores.entries()) {
    const filePath = resolveStoreFile(desc.filename);
    const bakPath = `${filePath}.bak`;
    let exists = false;
    let sizeBytes = 0;
    let mtimeIso = null;
    let backupExists = false;
    try {
      const stat = fs.statSync(filePath);
      exists = stat.isFile();
      sizeBytes = stat.size;
      mtimeIso = stat.mtime.toISOString();
    } catch {}
    try {
      backupExists = fs.existsSync(bakPath);
    } catch {}

    let recordCount = 0;
    try {
      if (typeof desc.count === 'function') recordCount = Number(desc.count()) || 0;
    } catch {}

    stores.push({
      name,
      filename: desc.filename,
      exists,
      backupExists,
      sizeBytes,
      recordCount,
      updatedAt: mtimeIso
    });
  }
  return {
    dataDir: getDataDir(),
    stores
  };
}

export function exportDatabaseSnapshot() {
  const snapshot = {
    exportedAt: new Date().toISOString(),
    service: 'archys-api',
    stores: {}
  };
  for (const [name, desc] of registeredStores.entries()) {
    try {
      snapshot.stores[name] = typeof desc.exportSafe === 'function'
        ? desc.exportSafe()
        : null;
    } catch {
      snapshot.stores[name] = null;
    }
  }
  return snapshot;
}
