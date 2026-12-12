import { randomBytes, createHash, timingSafeEqual as cryptoTimingSafeEqual } from 'node:crypto';
import {
  readJsonStoreSync,
  writeJsonStoreSync,
  registerStoreMeta,
  stripControlChars
} from './db.js';
import { HttpError } from './http.js';

const GLOBAL_CHAT_FILE = 'global-chat.json';
const ROOMS_FILE = 'listen-rooms.json';
const REPORTS_FILE = 'chat-reports.json';

export const LISTEN_ROOM_TTL_MS = 3 * 60 * 60 * 1000;
export const MAX_LISTEN_ROOMS = 2000;
export const ROOM_CODE_RE = /^[A-Z2-9]{6}$/;
export const MAX_GLOBAL_CHAT = 200;
export const MAX_ROOM_MESSAGES = 120;
export const ONLINE_WINDOW_MS = 90 * 1000;

export const ALLOWED_REACTIONS = ['❤️', '🔥', '🎵', '👏', '😂', '✨'];

let globalChatState = null; // { pinnedNote: {...} | null, messages: [...] }
let roomsMap = null; // Map<string, Room>
let reportsList = null; // Array
const globalOnlineClients = new Map(); // clientId -> { ts, name, username }

function timingSafeEqualToken(provided, expected) {
  const hashA = createHash('sha256').update(String(provided || '')).digest();
  const hashB = createHash('sha256').update(String(expected || '')).digest();
  return cryptoTimingSafeEqual(hashA, hashB);
}

export function sanitizeParticipantName(raw, fallback = 'Pendengar') {
  const cleaned = stripControlChars(raw, 32);
  return cleaned || fallback;
}

export function sanitizeChatText(raw, maxLen = 600) {
  return stripControlChars(raw, maxLen, { preserveNewlines: true });
}

export function sanitizeRoomTrack(rawTrack) {
  if (!rawTrack || typeof rawTrack !== 'object' || Array.isArray(rawTrack)) {
    return null;
  }
  const id = stripControlChars(rawTrack.id || rawTrack.videoId || '', 64);
  const title = stripControlChars(rawTrack.title || '', 180);
  if (!id || !title) return null;

  const artists = Array.isArray(rawTrack.artists)
    ? rawTrack.artists.slice(0, 8).map((a) => ({
        id: a?.id ? stripControlChars(a.id, 64) : null,
        name: stripControlChars(a?.name || '', 80)
      })).filter((a) => a.name)
    : [];

  const thumbnails = Array.isArray(rawTrack.thumbnails)
    ? rawTrack.thumbnails.slice(0, 4).map((t) => {
        const rawUrl = String(t?.url || '').trim();
        let safeThumb = '';
        if (rawUrl) {
          try {
            const p = new URL(rawUrl);
            if (p.protocol === 'https:' || p.protocol === 'http:') {
              safeThumb = p.toString().slice(0, 500);
            }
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
    type: stripControlChars(rawTrack.type || 'song', 24) || 'song',
    artist: typeof rawTrack.artist === 'string' ? stripControlChars(rawTrack.artist, 120) : undefined,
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

export function clampPositionMs(val) {
  const num = Number(val);
  if (!Number.isFinite(num) || num < 0) return 0;
  return Math.min(86400000, Math.floor(num));
}

function normalizeReactionsMap(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return {};
  const out = {};
  for (const emoji of ALLOWED_REACTIONS) {
    const arr = raw[emoji];
    if (Array.isArray(arr) && arr.length > 0) {
      const cleanIds = [...new Set(arr.map((x) => stripControlChars(x, 64)).filter(Boolean))].slice(0, 100);
      if (cleanIds.length > 0) out[emoji] = cleanIds;
    }
  }
  return out;
}

function normalizeGlobalMessage(m) {
  if (!m || typeof m !== 'object' || Array.isArray(m)) return null;
  const id = stripControlChars(m.id, 64);
  if (!id) return null;
  const type = ['text', 'room_invite', 'track_share'].includes(m.type) ? m.type : 'text';
  const replyTo = m.replyTo && typeof m.replyTo === 'object' && !Array.isArray(m.replyTo)
    ? {
        id: stripControlChars(m.replyTo.id, 64),
        senderName: sanitizeParticipantName(m.replyTo.senderName, ''),
        text: sanitizeChatText(m.replyTo.text, 160)
      }
    : null;
  const track = type === 'track_share' ? sanitizeRoomTrack(m.track) : null;
  let roomInvite = null;
  if (type === 'room_invite' && m.roomInvite && typeof m.roomInvite === 'object') {
    roomInvite = {
      roomCode: stripControlChars(m.roomInvite.roomCode, 12).toUpperCase(),
      roomName: sanitizeParticipantName(m.roomInvite.roomName, 'Ruang Dengar Bersama'),
      hostUsername: stripControlChars(m.roomInvite.hostUsername, 32).toLowerCase(),
      trackTitle: stripControlChars(m.roomInvite.trackTitle, 180),
      trackArtist: stripControlChars(m.roomInvite.trackArtist, 120),
      trackThumb: stripControlChars(m.roomInvite.trackThumb, 500),
      memberCount: Math.max(1, Number(m.roomInvite.memberCount) || 1)
    };
  }
  return {
    id,
    senderId: stripControlChars(m.senderId, 80),
    senderName: sanitizeParticipantName(m.senderName, 'Archys Listener'),
    senderUsername: stripControlChars(m.senderUsername, 32).toLowerCase(),
    senderPicture: stripControlChars(m.senderPicture, 180000),
    type,
    text: sanitizeChatText(m.text, 600),
    replyTo: replyTo && replyTo.id && replyTo.senderName ? replyTo : null,
    roomInvite,
    track,
    reactions: normalizeReactionsMap(m.reactions),
    createdAt: Number.isFinite(Number(m.createdAt)) ? Number(m.createdAt) : Date.now()
  };
}

function ensureGlobalChatLoaded() {
  if (globalChatState) return globalChatState;
  const parsed = readJsonStoreSync(
    GLOBAL_CHAT_FILE,
    () => ({ pinnedNote: null, messages: [] }),
    (raw) => {
      if (Array.isArray(raw)) {
        return {
          pinnedNote: null,
          messages: raw.map(normalizeGlobalMessage).filter(Boolean).slice(-MAX_GLOBAL_CHAT)
        };
      }
      if (raw && typeof raw === 'object') {
        const rawMsgs = Array.isArray(raw.messages) ? raw.messages : [];
        let pinnedNote = null;
        if (raw.pinnedNote && typeof raw.pinnedNote === 'object' && raw.pinnedNote.text) {
          pinnedNote = {
            title: stripControlChars(raw.pinnedNote.title || 'Info Komunitas', 80) || 'Info Komunitas',
            text: sanitizeChatText(raw.pinnedNote.text, 280),
            updatedAt: Number(raw.pinnedNote.updatedAt) || Date.now()
          };
        }
        return {
          pinnedNote,
          messages: rawMsgs.map(normalizeGlobalMessage).filter(Boolean).slice(-MAX_GLOBAL_CHAT)
        };
      }
      return null;
    }
  );
  globalChatState = parsed;
  return globalChatState;
}

function persistGlobalChatState() {
  const st = ensureGlobalChatLoaded();
  st.messages = st.messages.slice(-MAX_GLOBAL_CHAT);
  writeJsonStoreSync(GLOBAL_CHAT_FILE, st);
  return st;
}

export function getGlobalChatSnapshot() {
  const st = ensureGlobalChatLoaded();
  return {
    pinnedNote: st.pinnedNote ? { ...st.pinnedNote } : null,
    messages: st.messages.slice(-100)
  };
}

export function appendGlobalChatMessage(msg) {
  const st = ensureGlobalChatLoaded();
  const normalized = normalizeGlobalMessage(msg);
  if (!normalized) throw new HttpError('Pesan tidak valid', 400);
  st.messages.push(normalized);
  if (st.messages.length > MAX_GLOBAL_CHAT) {
    st.messages = st.messages.slice(-MAX_GLOBAL_CHAT);
  }
  persistGlobalChatState();
  return normalized;
}

export function toggleGlobalChatReaction({ messageId, emoji, userId }) {
  if (!ALLOWED_REACTIONS.includes(emoji)) {
    throw new HttpError('Reaksi emoji tidak didukung', 400);
  }
  const cleanId = stripControlChars(messageId, 64);
  const cleanUser = stripControlChars(userId, 80);
  if (!cleanId || !cleanUser) throw new HttpError('Parameter reaksi tidak lengkap', 400);

  const st = ensureGlobalChatLoaded();
  const msg = st.messages.find((m) => m.id === cleanId);
  if (!msg) throw new HttpError('Pesan tidak ditemukan', 404);

  msg.reactions = normalizeReactionsMap(msg.reactions);
  const existing = new Set(msg.reactions[emoji] || []);
  if (existing.has(cleanUser)) {
    existing.delete(cleanUser);
  } else {
    existing.add(cleanUser);
  }
  if (existing.size === 0) {
    delete msg.reactions[emoji];
  } else {
    msg.reactions[emoji] = [...existing].slice(0, 100);
  }
  persistGlobalChatState();
  return msg;
}

export function deleteGlobalChatMessageById(messageId, { requesterId = null, isAdmin = false } = {}) {
  const cleanId = stripControlChars(messageId, 64);
  if (!cleanId) throw new HttpError('messageId wajib diisi', 400);
  const st = ensureGlobalChatLoaded();
  const idx = st.messages.findIndex((m) => m.id === cleanId);
  if (idx < 0) throw new HttpError('Pesan tidak ditemukan', 404);

  const target = st.messages[idx];
  if (!isAdmin) {
    if (!requesterId || target.senderId !== requesterId) {
      throw new HttpError('Hanya pengirim pesan yang dapat menghapus pesan ini', 403);
    }
  }
  st.messages.splice(idx, 1);
  persistGlobalChatState();
  return true;
}

export function setGlobalChatPinnedNote(input) {
  const st = ensureGlobalChatLoaded();
  if (!input || !input.text || !String(input.text).trim()) {
    st.pinnedNote = null;
  } else {
    st.pinnedNote = {
      title: stripControlChars(input.title || 'Sorotan Komunitas', 80) || 'Sorotan Komunitas',
      text: sanitizeChatText(input.text, 280),
      updatedAt: Date.now()
    };
  }
  persistGlobalChatState();
  return st.pinnedNote;
}

// ---------------------------------------------------------------------------
// LISTEN TOGETHER ROOMS (In-memory + atomic JSON persistence)
// ---------------------------------------------------------------------------
function normalizeRoomObject(r) {
  if (!r || typeof r !== 'object' || Array.isArray(r)) return null;
  const code = stripControlChars(r.roomCode, 12).toUpperCase();
  if (!ROOM_CODE_RE.test(code)) return null;
  return {
    roomCode: code,
    name: sanitizeParticipantName(r.name, `Ruang ${r.hostName || 'Host'}`),
    hostToken: stripControlChars(r.hostToken, 96),
    hostId: stripControlChars(r.hostId, 80),
    hostName: sanitizeParticipantName(r.hostName, 'Host'),
    hostUsername: stripControlChars(r.hostUsername, 32).toLowerCase(),
    isPublic: r.isPublic !== false,
    allowAllControl: Boolean(r.allowAllControl),
    allowRequests: r.allowRequests !== false,
    members: Array.isArray(r.members) ? r.members.map((m) => sanitizeParticipantName(m, '')).filter(Boolean).slice(0, 30) : [],
    memberProfiles: Array.isArray(r.memberProfiles) ? r.memberProfiles.slice(0, 30) : [],
    track: sanitizeRoomTrack(r.track),
    queue: Array.isArray(r.queue) ? r.queue.map(sanitizeRoomTrack).filter(Boolean).slice(0, 40) : [],
    requests: Array.isArray(r.requests) ? r.requests.slice(0, 30) : [],
    messages: Array.isArray(r.messages)
      ? r.messages.slice(-MAX_ROOM_MESSAGES).map((msg) => ({
          id: stripControlChars(msg?.id, 64) || `rmsg_${randomBytes(4).toString('hex')}`,
          senderId: stripControlChars(msg?.senderId, 80),
          senderName: sanitizeParticipantName(msg?.senderName, 'Anggota'),
          senderUsername: stripControlChars(msg?.senderUsername, 32).toLowerCase(),
          senderPicture: stripControlChars(msg?.senderPicture, 180000),
          text: sanitizeChatText(msg?.text, 500),
          type: ['text', 'system', 'track_share'].includes(msg?.type) ? msg.type : 'text',
          track: msg?.type === 'track_share' ? sanitizeRoomTrack(msg?.track) : null,
          replyTo: msg?.replyTo && typeof msg.replyTo === 'object'
            ? {
                id: stripControlChars(msg.replyTo.id, 64),
                senderName: sanitizeParticipantName(msg.replyTo.senderName, ''),
                text: sanitizeChatText(msg.replyTo.text, 140)
              }
            : null,
          reactions: normalizeReactionsMap(msg?.reactions),
          createdAt: Number(msg?.createdAt) || Date.now()
        }))
      : [],
    kickedIds: Array.isArray(r.kickedIds) ? r.kickedIds.slice(-100) : [],
    isPlaying: Boolean(r.isPlaying),
    positionMs: clampPositionMs(r.positionMs),
    updatedAt: Number(r.updatedAt) || Date.now()
  };
}

export function ensureRoomsLoaded() {
  if (roomsMap) return roomsMap;
  const loaded = readJsonStoreSync(
    ROOMS_FILE,
    () => ({}),
    (raw) => (raw && typeof raw === 'object' && !Array.isArray(raw) ? raw : null)
  );
  roomsMap = new Map();
  const now = Date.now();
  for (const [code, val] of Object.entries(loaded)) {
    const room = normalizeRoomObject({ ...val, roomCode: code });
    if (room && now - room.updatedAt <= LISTEN_ROOM_TTL_MS) {
      roomsMap.set(room.roomCode, room);
    }
  }
  return roomsMap;
}

export function persistRoomsToDisk() {
  if (!roomsMap) return;
  const obj = {};
  for (const [code, room] of roomsMap.entries()) {
    obj[code] = room;
  }
  writeJsonStoreSync(ROOMS_FILE, obj);
}

export function cleanupListenRooms() {
  const map = ensureRoomsLoaded();
  const now = Date.now();
  let changed = false;
  for (const [code, room] of map.entries()) {
    if (now - room.updatedAt > LISTEN_ROOM_TTL_MS) {
      map.delete(code);
      changed = true;
    }
  }
  while (map.size >= MAX_LISTEN_ROOMS) {
    let oldestCode = null;
    let oldestUpdated = Infinity;
    for (const [code, room] of map.entries()) {
      if (room.updatedAt < oldestUpdated) {
        oldestUpdated = room.updatedAt;
        oldestCode = code;
      }
    }
    if (!oldestCode) break;
    map.delete(oldestCode);
    changed = true;
  }
  if (changed) {
    try { persistRoomsToDisk(); } catch {}
  }
  return map;
}

export function generateRoomCode() {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = randomBytes(6);
  let out = '';
  for (let i = 0; i < 6; i += 1) {
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}

export function isRoomHostToken(room, hostToken) {
  const tok = String(hostToken || '').trim();
  return Boolean(tok && room?.hostToken && timingSafeEqualToken(tok, room.hostToken));
}

export function appendRoomSystemMessage(room, text) {
  const clean = sanitizeChatText(text, 180);
  if (!clean) return;
  room.messages = [
    ...(room.messages || []).slice(-(MAX_ROOM_MESSAGES - 1)),
    {
      id: `sys_${randomBytes(5).toString('hex')}`,
      senderId: 'system',
      senderName: 'Archys',
      senderUsername: '',
      senderPicture: '',
      text: clean,
      type: 'system',
      reactions: {},
      createdAt: Date.now()
    }
  ];
}

// ---------------------------------------------------------------------------
// ONLINE PRESENCE & REPORTS
// ---------------------------------------------------------------------------
export function touchOnlineClient(clientId, profile = null) {
  const now = Date.now();
  for (const [id, entry] of globalOnlineClients.entries()) {
    if (now - entry.ts > ONLINE_WINDOW_MS) globalOnlineClients.delete(id);
  }
  if (clientId) {
    const cleanId = stripControlChars(clientId, 64);
    if (cleanId) {
      globalOnlineClients.set(cleanId, {
        ts: now,
        name: sanitizeParticipantName(profile?.name, ''),
        username: stripControlChars(profile?.username, 32).toLowerCase()
      });
    }
  }
  const rooms = ensureRoomsLoaded();
  return Math.max(1, globalOnlineClients.size + rooms.size);
}

export function getOnlineClientSummary() {
  const now = Date.now();
  for (const [id, entry] of globalOnlineClients.entries()) {
    if (now - entry.ts > ONLINE_WINDOW_MS) globalOnlineClients.delete(id);
  }
  const named = [];
  for (const entry of globalOnlineClients.values()) {
    if (entry.username || entry.name) {
      named.push(entry.username ? `@${entry.username}` : entry.name);
      if (named.length >= 12) break;
    }
  }
  return {
    onlineCount: Math.max(1, globalOnlineClients.size + ensureRoomsLoaded().size),
    sampleHandles: named
  };
}

function ensureReportsLoaded() {
  if (reportsList) return reportsList;
  reportsList = readJsonStoreSync(
    REPORTS_FILE,
    () => [],
    (raw) => (Array.isArray(raw) ? raw.slice(-500) : null)
  );
  return reportsList;
}

export function appendChatReport(report) {
  const list = ensureReportsLoaded();
  const entry = {
    id: stripControlChars(report.id || `rep_${randomBytes(5).toString('hex')}`, 48),
    messageId: stripControlChars(report.messageId, 64),
    reason: sanitizeChatText(report.reason || 'Dilaporkan pengguna', 200),
    reportedBy: stripControlChars(report.reportedBy || 'anonymous', 80),
    messagePreview: sanitizeChatText(report.messagePreview || '', 200),
    createdAt: report.createdAt || new Date().toISOString()
  };
  list.push(entry);
  if (list.length > 500) reportsList = list.slice(-500);
  writeJsonStoreSync(REPORTS_FILE, reportsList);
  return entry;
}

export function listChatReports(limit = 50) {
  const list = ensureReportsLoaded();
  const safeLimit = Math.max(1, Math.min(200, Number(limit) || 50));
  return [...list].reverse().slice(0, safeLimit);
}

export function resolveChatReport(reportId, { deleteMessage = false } = {}) {
  const cleanId = stripControlChars(reportId, 48);
  const list = ensureReportsLoaded();
  const idx = list.findIndex((r) => r.id === cleanId);
  if (idx < 0) return false;
  const [removed] = list.splice(idx, 1);
  writeJsonStoreSync(REPORTS_FILE, list);
  if (deleteMessage && removed?.messageId) {
    try {
      deleteGlobalChatMessageById(removed.messageId, { isAdmin: true });
    } catch {}
  }
  return true;
}

registerStoreMeta('globalChat', {
  filename: GLOBAL_CHAT_FILE,
  count: () => ensureGlobalChatLoaded().messages.length,
  flush: () => persistGlobalChatState(),
  exportSafe: () => ensureGlobalChatLoaded()
});

registerStoreMeta('listenRooms', {
  filename: ROOMS_FILE,
  count: () => ensureRoomsLoaded().size,
  flush: () => persistRoomsToDisk(),
  exportSafe: () => Array.from(ensureRoomsLoaded().values()).map(({ hostToken, ...rest }) => rest)
});

registerStoreMeta('chatReports', {
  filename: REPORTS_FILE,
  count: () => ensureReportsLoaded().length,
  flush: () => writeJsonStoreSync(REPORTS_FILE, ensureReportsLoaded()),
  exportSafe: () => ensureReportsLoaded()
});
