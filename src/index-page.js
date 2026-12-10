import { Router } from 'express';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const DASHBOARD_HTML_PATH = join(__dirname, 'web', 'dashboard.html');
const DASHBOARD_JS_PATH = join(__dirname, 'web', 'dashboard.js');

export function buildIndexRouter() {
  const router = Router();

  const sendDashboard = (req, res) => {
    const html = readFileSync(DASHBOARD_HTML_PATH, 'utf8');
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Cache-Control', 'no-store');
    res.send(html);
  };

  router.get('/', sendDashboard);
  router.get('/dashboard', sendDashboard);
  router.get('/dashboard/', sendDashboard);

  router.get('/dashboard.js', (req, res) => {
    const script = readFileSync(DASHBOARD_JS_PATH, 'utf8');
    res.setHeader('Content-Type', 'application/javascript; charset=utf-8');
    res.setHeader('Cache-Control', 'no-store');
    res.send(script);
  });

  return router;
}

export function indexPage() {
  return readFileSync(DASHBOARD_HTML_PATH, 'utf8');
}
