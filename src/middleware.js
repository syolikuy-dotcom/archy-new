import crypto from 'node:crypto';
import { config, authEnabled, verifyWebToken, verifyUserToken, adminConfigured, verifyAdminPasscode } from './config.js';

function resolveClientIp(req) {
  const cfIp = req.get('cf-connecting-ip')?.split(',')[0]?.trim();
  if (cfIp) return cfIp;
  return req.ip || req.socket.remoteAddress || 'unknown';
}

function createRateLimiter({ windowMs, max, prefix }) {
  const buckets = new Map();
  let lastSweep = Date.now();

  return function limiter(req, res, next) {
    const now = Date.now();
    const ip = resolveClientIp(req);
    const key = `${prefix}:${ip}`;

    if (now - lastSweep > windowMs || buckets.size > 10000) {
      for (const [bKey, bucket] of buckets) {
        if (bucket.reset < now) buckets.delete(bKey);
      }
      lastSweep = now;
    }

    let bucket = buckets.get(key);
    if (!bucket || bucket.reset < now) {
      bucket = { count: 0, reset: now + windowMs };
      buckets.set(key, bucket);
    }
    bucket.count++;

    res.setHeader('X-RateLimit-Limit', String(max));
    res.setHeader('X-RateLimit-Remaining', String(Math.max(0, max - bucket.count)));
    res.setHeader('X-RateLimit-Reset', String(Math.ceil(bucket.reset / 1000)));

    if (bucket.count > max) {
      const retryAfter = Math.ceil((bucket.reset - now) / 1000);
      res.setHeader('Retry-After', String(retryAfter));
      return res.status(429).json({
        success: false,
        error: 'rate limit exceeded',
        retryAfterSeconds: retryAfter
      });
    }
    next();
  };
}

export const rateLimit = createRateLimiter({
  windowMs: config.rateLimitWindowMs,
  max: config.rateLimitMax,
  prefix: 'global'
});

export const strictAuthRateLimit = createRateLimiter({
  windowMs: 5 * 60 * 1000,
  max: 45,
  prefix: 'auth'
});

export const adminRateLimit = createRateLimiter({
  windowMs: 15 * 60 * 1000,
  max: 60,
  prefix: 'admin'
});

export const downloadRateLimit = createRateLimiter({
  windowMs: 60 * 1000,
  max: 40,
  prefix: 'dl'
});

function timingSafeEqual(a, b) {
  const bufA = Buffer.from(String(a));
  const bufB = Buffer.from(String(b));
  if (bufA.length !== bufB.length) {
    crypto.timingSafeEqual(bufA, bufA);
    return false;
  }
  return crypto.timingSafeEqual(bufA, bufB);
}

export function apiKeyAuth(req, res, next) {
  if (!authEnabled()) return next();
  const reqPath = req.path || '';
  if (
    reqPath === '/health'
    || reqPath === '/node/info'
    || reqPath === '/node/info/'
    || reqPath === '/app/update'
    || reqPath === '/app/update/'
    || reqPath === '/app/heartbeat'
    || reqPath === '/app/heartbeat/'
    || reqPath === '/auth/status'
    || reqPath === '/auth/status/'
    || reqPath === '/auth/google/start'
    || reqPath === '/auth/google/callback'
    || reqPath === '/auth/google/callback/'
    || reqPath === '/auth/ytm-session'
    || reqPath === '/auth/ytm-session/'
    || reqPath === '/auth/me'
    || reqPath === '/auth/me/'
    || reqPath.startsWith('/user/')
    || reqPath.startsWith('/sync/')
    || reqPath === '/listen-together'
    || reqPath.startsWith('/listen-together/')
    || reqPath === '/admin/verify'
    || reqPath === '/admin/stats'
    || reqPath === '/admin/routes'
    || reqPath === '/admin/overview'
    || reqPath === '/admin/overview/'
    || reqPath.startsWith('/admin/')
    || reqPath === '/notifications'
    || reqPath === '/notifications/'
    || reqPath === '/notifications/stream'
    || reqPath === '/notifications/stream/'
  ) {
    return next();
  }

  const userToken = req.get('x-user-token')
    || (req.get('authorization')?.startsWith('Bearer ') ? req.get('authorization').slice(7).trim() : null)
    || null;
  if (userToken) {
    const userClaims = verifyUserToken(String(userToken));
    if (userClaims && userClaims.sub) {
      return next();
    }
  }

  const webToken = req.get('x-web-token') || req.query.web_token || null;
  if (webToken && verifyWebToken(String(webToken))) {
    return next();
  }

  const provided = req.get('x-api-key')
    || (req.get('authorization')?.startsWith('Bearer ') ? req.get('authorization').slice(7) : null)
    || req.query.api_key
    || null;

  if (!provided) {
    return res.status(401).json({
      success: false,
      error: 'unauthorized'
    });
  }

  const match = config.apiKeys.some((key) => timingSafeEqual(provided, key));
  if (!match) {
    return res.status(401).json({
      success: false,
      error: 'unauthorized'
    });
  }
  next();
}

export function requireAdminAuth(req, res, next) {
  if (!adminConfigured()) {
    return res.status(403).json({
      success: false,
      error: 'admin access disabled'
    });
  }
  const passcode = req.get('x-admin-passcode') || '';
  if (!verifyAdminPasscode(passcode)) {
    return res.status(403).json({
      success: false,
      error: 'forbidden'
    });
  }
  next();
}

const FORBIDDEN_KEYS = new Set(['__proto__', 'constructor', 'prototype']);
const CONTROL_CHAR_RE = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;

function inspectUntrustedPayload(value, state = { count: 0 }, depth = 0) {
  if (depth > 8) return 'payload nesting depth exceeded';
  if (value === null || value === undefined) return null;
  if (typeof value === 'string') {
    if (CONTROL_CHAR_RE.test(value)) {
      return 'input contains disallowed control characters';
    }
    return null;
  }
  if (typeof value !== 'object') return null;
  if (Array.isArray(value)) {
    if (value.length > 1000) return 'array payload too large';
    for (let i = 0; i < value.length; i += 1) {
      state.count += 1;
      if (state.count > 4000) return 'payload complexity limit exceeded';
      const err = inspectUntrustedPayload(value[i], state, depth + 1);
      if (err) return err;
    }
    return null;
  }
  const keys = Object.getOwnPropertyNames(value);
  for (const key of keys) {
    state.count += 1;
    if (state.count > 4000) return 'payload complexity limit exceeded';
    if (FORBIDDEN_KEYS.has(key) || CONTROL_CHAR_RE.test(key)) {
      return `disallowed payload key '${key}'`;
    }
    const err = inspectUntrustedPayload(value[key], state, depth + 1);
    if (err) return err;
  }
  return null;
}

export function securityHeaders(req, res, next) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Permissions-Policy', 'camera=(), geolocation=(), microphone=(), payment=()');
  next();
}

export function noStore(req, res, next) {
  res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate, private');
  res.setHeader('Pragma', 'no-cache');
  res.setHeader('Expires', '0');
  next();
}

export function validateInput(req, res, next) {
  const suspicious = /(\b(SELECT|INSERT|UPDATE|DELETE|DROP|UNION)\b.*\b(FROM|INTO|TABLE)\b)|(<script)|javascript:|on\w+\s*=/i;
  for (const [key, value] of Object.entries(req.query)) {
    if (FORBIDDEN_KEYS.has(key)) {
      return res.status(400).json({
        success: false,
        error: `invalid parameter '${key}'`
      });
    }
    if (typeof value === 'string' && CONTROL_CHAR_RE.test(value)) {
      return res.status(400).json({
        success: false,
        error: `invalid characters in parameter '${key}'`
      });
    }
    if (typeof value === 'string' && suspicious.test(value) && key !== 'q' && key !== 'query') {
      return res.status(400).json({
        success: false,
        error: `invalid input in parameter '${key}'`
      });
    }
    if (typeof value === 'string' && value.length > 500) {
      return res.status(400).json({
        success: false,
        error: `parameter '${key}' too long (max 500 chars)`
      });
    }
  }

  if (req.body && typeof req.body === 'object') {
    const bodyErr = inspectUntrustedPayload(req.body);
    if (bodyErr) {
      return res.status(400).json({
        success: false,
        error: bodyErr
      });
    }
  }
  next();
}

export function notFound(req, res) {
  res.status(404).json({
    success: false,
    error: 'not found'
  });
}

export function errorHandler(err, req, res, next) {
  const status = err.status || err.statusCode || 500;
  const isClientError = status >= 400 && status < 500;
  const log = status >= 500 ? console.error : console.warn;
  log(`[${new Date().toISOString()}] ${req.method} ${req.path} -> ${status}: ${err.message}`);

  if (res.headersSent) return next(err);

  const body = {
    success: false,
    error: isClientError ? (err.message || 'bad request') : 'internal server error',
    status
  };
  if (isClientError && err.details && typeof err.details === 'object') {
    body.details = err.details;
  }
  res.status(status).json(body);
}

export function asyncHandler(fn) {
  return (req, res, next) => {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}
