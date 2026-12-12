import express from 'express';
import helmet from 'helmet';
import compression from 'compression';
import { config } from './config.js';
import { flushAllStores } from './lib/db.js';
import { rateLimit, apiKeyAuth, validateInput, securityHeaders, notFound, errorHandler, requireAdminAuth, adminRateLimit } from './middleware.js';
import apiRouter from './routes.js';
import { buildDocsRouter } from './docs.js';
import { buildIndexRouter } from './index-page.js';

process.on('unhandledRejection', (reason) => {
  console.error(`[unhandledRejection] ${reason instanceof Error ? reason.message : reason}`);
});

process.on('uncaughtException', (err) => {
  console.error(`[uncaughtException] ${err?.message || err}`);
});

const app = express();
app.disable('x-powered-by');
app.set('trust proxy', config.trustProxy);
app.use(securityHeaders);

app.use(helmet({
  referrerPolicy: { policy: 'no-referrer' },
  xFrameOptions: false,
  contentSecurityPolicy: {
    useDefaults: true,
    directives: {
      'default-src': ["'self'"],
      'style-src': ["'self'", "'unsafe-inline'", 'https://fonts.googleapis.com'],
      'font-src': ["'self'", 'https://fonts.gstatic.com', 'data:'],
      'script-src': ["'self'", "'unsafe-inline'"],
      'script-src-attr': ["'unsafe-inline'"],
      'img-src': ["'self'", 'https:', 'http:', 'data:', 'blob:'],
      'media-src': ["'self'", 'https:', 'http:', 'blob:'],
      'connect-src': ["'self'", 'https:', 'http:'],
      'object-src': ["'none'"],
      'base-uri': ["'self'"],
      'form-action': ["'self'"],
      'frame-ancestors': null,
      'upgrade-insecure-requests': null
    }
  },
  crossOriginResourcePolicy: { policy: 'cross-origin' }
}));

app.use(compression({
  filter: (req, res) => {
    if (req.path.includes('/proxy-stream') || req.path.includes('/notifications/stream')) return false;
    return compression.filter(req, res);
  }
}));

app.use((req, res, next) => {
  const origin = req.get('origin');
  const rawCors = String(config.corsOrigin || '*').trim();
  if (rawCors === '*') {
    res.setHeader('Access-Control-Allow-Origin', '*');
  } else if (origin && rawCors.split(',').map((o) => o.trim()).includes(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
    res.setHeader('Vary', 'Origin');
  }
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, DELETE, HEAD, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, X-API-Key, X-Web-Token, X-User-Token, X-Admin-Passcode, Authorization, Range');
  res.setHeader('Access-Control-Expose-Headers', 'Content-Length, Content-Range, Accept-Ranges, Content-Type');
  res.setHeader('Access-Control-Max-Age', '86400');
  if (req.method === 'OPTIONS') {
    res.status(204).end();
    return;
  }
  next();
});

app.use(express.json({ limit: '1mb', strict: true }));

app.get('/favicon.ico', (req, res) => res.status(204).end());

if (config.publicDocs) {
  app.use('/docs', buildDocsRouter());
} else {
  app.use('/docs', adminRateLimit, requireAdminAuth, buildDocsRouter());
}

app.use('/api', rateLimit, apiKeyAuth, validateInput, apiRouter);
app.use('/', buildIndexRouter());
app.use('/', rateLimit, apiKeyAuth, validateInput, apiRouter);

app.use(notFound);
app.use(errorHandler);

const server = app.listen(config.port, config.host, () => {
  console.log(`[archys-api] listening on ${config.host}:${config.port} (env=${config.nodeEnv}, auth=${config.apiKeys.length ? 'on' : 'off'})`);
});
server.headersTimeout = 15000;
server.keepAliveTimeout = 65000;
server.requestTimeout = 120000;

let shuttingDown = false;
function shutdown(signal) {
  if (shuttingDown) return;
  shuttingDown = true;
  console.log(`[archys-api] ${signal} received, flushing stores and closing server`);
  try {
    flushAllStores();
  } catch (err) {
    console.warn(`[archys-api] flush warning: ${err?.message || err}`);
  }
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(0), 8000).unref();
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));

export default app;

