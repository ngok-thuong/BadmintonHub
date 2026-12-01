// Playwright harness for the Flutter web build. Flutter paints to a canvas; accessibility (semantics) is switched on so the
// DOM carries labels we can click / read, while screenshots capture the real rendered frame.
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
const require = createRequire('/tmp/bh-pw/');
const { chromium } = require('playwright-core');
// Ports follow env.sh (E2E_WEB_PORT / E2E_API_PORT) so a second stack can run beside the walk-through's.
// E2E_HOST: the host the web build was built against (a LAN IP for a stack other devices open; see build.sh).
// E2E_OUT: screenshot root (default badmintonhub-fe/mobile/e2e-artifacts/).
const HOST = process.env.E2E_HOST || '127.0.0.1';
export const WEB = `http://${HOST}:${process.env.E2E_WEB_PORT || 8192}`;
export const API = `http://${HOST}:${process.env.E2E_API_PORT || 8110}/api/v1`;
export const PASSWORD = 'SmashClub@2026';

// `startN` continues the screenshot numbering when a journey needs a second person (a second browser).
export async function launch(journey, startN = 0) {
  const root = process.env.E2E_OUT ? process.env.E2E_OUT.replace(/\/?$/, '/') : new URL('../../e2e-artifacts/', import.meta.url).pathname;
  const out = root + journey + '/';
  mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', headless: true,
    // WebCrypto (flutter_secure_storage web) needs a secure context: a LAN-IP http origin has to be whitelisted.
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox', ...(HOST === '127.0.0.1' || HOST === 'localhost' ? [] : [`--unsafely-treat-insecure-origin-as-secure=${WEB}`])] });
  // 390×844 (iPhone 12–14 logical size) like the QA audit of 01/12/2026.
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1, timezoneId: 'Asia/Ho_Chi_Minh' });
  const page = await ctx.newPage();
  const log = { console: [], apiErrors: [], apiCalls: [] };
  page.on('console', (m) => { if (m.type() === 'error' || /overflowed|EXCEPTION CAUGHT/.test(m.text())) log.console.push(m.text().slice(0, 300)); });
  page.on('pageerror', (e) => log.console.push('PAGEERROR ' + e.message));
  page.on('response', (r) => {
    if (!r.url().startsWith(API)) return;
    const line = `${r.status()} ${r.request().method()} ${r.url().replace(API, '')}`;
    log.apiCalls.push(line);
    if (r.status() >= 400) log.apiErrors.push(line);
    r.json().then((j) => { if (j && j.debug_code) log.debugCode = j.debug_code; }).catch(() => {});
  });
  let n = startN;
  const h = {
    browser, ctx, page, log, out,
    get shots() { return n; },
    // Continue numbering after a second browser took some shots (`launch(journey, h.shots)` … `h.renumber(d.shots)`).
    renumber(v) { n = v; },
    async open(path = '/') {
      await page.goto(WEB + path, { waitUntil: 'load' });
      await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60000 });
      await page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
      await page.waitForTimeout(1500);
    },
    async shot(name) {
      n++;
      const f = `${out}${String(n).padStart(2, '0')}-${name}.png`;
      await page.screenshot({ path: f });
      console.log('  shot', f.split('e2e-artifacts/')[1]);
    },
    async texts() {
      return page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
        .filter((e) => !e.querySelector('flt-semantics'))
        .map((e) => (e.getAttribute('aria-label') || e.textContent || '').trim().replace(/\s+/g, ' ')).filter(Boolean));
    },
    // Labels of every semantics node, containers included (a row with a button inside is not a leaf).
    async allTexts() {
      return page.evaluate(() => [...document.querySelectorAll('flt-semantics')]
        .map((e) => (e.getAttribute('aria-label') || '').trim().replace(/\s+/g, ' ')).filter(Boolean));
    },
    async hasAny(re) { return (await h.allTexts()).some((t) => re.test(t)); },
    async has(re) { return (await h.texts()).some((t) => re.test(t)); },
    async waitText(re, ms = 15000) {
      const t0 = Date.now();
      while (Date.now() - t0 < ms) { if (await h.has(re)) return true; await page.waitForTimeout(300); }
      throw new Error('timeout waiting for text ' + re + '; visible: ' + (await h.texts()).slice(0, 40).join(' | '));
    },
    // Click the smallest semantics node whose label matches.
    async click(re, opts = {}) {
      await h.waitText(re, opts.timeout ?? 15000);
      // One evaluate = one DOM snapshot (the semantics tree is rebuilt whenever a toast or animation changes the frame).
      // pick:'last' = the lowest match on screen (e.g. a CTA button sharing its label with the page title).
      const best = await page.evaluate(({ src, flags, last }) => {
        const re = new RegExp(src, flags); let best = null;
        for (const e of document.querySelectorAll('flt-semantics')) {
          const t = (e.getAttribute('aria-label') || e.textContent || '').trim().replace(/\s+/g, ' ');
          if (!re.test(t)) continue;
          const r = e.getBoundingClientRect();
          if (r.width < 2 || r.bottom < 0 || r.top > innerHeight) continue;
          const b = { x: r.x, y: r.y, width: r.width, height: r.height };
          if (!best || (last ? b.y > best.b.y : b.width * b.height < best.b.width * best.b.height)) best = { b };
        }
        return best;
      }, { src: re.source, flags: re.flags, last: opts.pick === 'last' });
      if (!best) throw new Error('no clickable ' + re);
      await page.mouse.click(best.b.x + best.b.width / 2, best.b.y + best.b.height / 2);
      await page.waitForTimeout(opts.settle ?? 800);
    },
    // Flutter web only attaches an <input> while a field has focus, so fields are focused by coordinates.
    async fillAt(x, y, text) { await h.tap(x, y, 700); await h.type(text); },
    // Sign in through the real login screen (email + password).
    async login(email, password = PASSWORD) {
      // Headless typing occasionally drops a character while the screen is still animating: one retry on a fresh page.
      for (let attempt = 1; ; attempt++) {
        await h.open('/'); await page.waitForTimeout(2000);
        await h.click(/^Tôi đã có tài khoản$/, { settle: 1500 });
        await h.waitText(/^EMAIL$/); await page.waitForTimeout(1800);
        await h.fillAt(200, 498, email); await h.fillAt(190, 588, password);
        await h.click(/^Đăng nhập$/, { pick: 'last', settle: 3500 });
        const t0 = Date.now();
        while (!/\/home$/.test(page.url()) && Date.now() - t0 < 15000) await page.waitForTimeout(300);
        if (/\/home$/.test(page.url())) return;
        if (attempt === 2) throw new Error('login did not reach /home: ' + page.url());
      }
    },
    // In-app navigation (hash routing) without a full reload (keeps the signed-in session + provider state).
    async go(path) { await page.evaluate((p) => { location.hash = p; }, path); await page.waitForTimeout(2500); },
    async scroll(dy, x = 196, y = 500) { await page.mouse.move(x, y); await page.mouse.wheel(0, dy); await page.waitForTimeout(900); },
    async tap(x, y, settle = 600) { await page.mouse.click(x, y); await page.waitForTimeout(settle); },
    async type(text) { await page.keyboard.type(text, { delay: 15 }); await page.waitForTimeout(300); },
  };
  return h;
}

export async function api(method, path, body, token, headers = {}) {
  const r = await fetch(API + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}), ...headers },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: r.status, json: await r.json().catch(() => null) };
}
export const demo = (name) => name + '@demo.smashclub.app';
// Direct API sign-in (for the "other person" in a journey and for backend cross-checks).
export async function apiLogin(email, password = PASSWORD) {
  const r = await api('POST', '/auth/password/login', { email, password });
  if (r.status !== 200) throw new Error('api login ' + email + ' → ' + r.status + ' ' + JSON.stringify(r.json));
  return { token: r.json.access_token, user: r.json.user };
}
export function expect(cond, msg) { if (!cond) throw new Error(msg); }

// Shared step runner: records PASS/FAIL per step, screenshots failures, prints a summary + API log at the end.
export function runner(h, journey) {
  const steps = [];
  return {
    steps,
    async step(name, fn) {
      try { await fn(); steps.push(['PASS', name]); console.log('PASS', name); }
      catch (e) { steps.push(['FAIL', name, e.message]); console.log('FAIL', name, e.message); await h.shot('FAIL-' + name.replace(/\W+/g, '_').slice(0, 40)); throw e; }
    },
    note(name, msg) { steps.push(['NOTE', name, msg]); console.log('NOTE', name, msg); },
    async finish() {
      console.log('--- visible: ' + (await h.texts()).join(' | ').slice(0, 1500));
      console.log('--- ' + journey + ' summary'); for (const s of steps) console.log(s.join(' · '));
      console.log('--- api calls\n' + h.log.apiCalls.join('\n'));
      console.log('--- api errors: ' + JSON.stringify(h.log.apiErrors) + '\n--- console: ' + JSON.stringify(h.log.console));
      await h.browser.close();
      process.exit(steps.some((s) => s[0] === 'FAIL') ? 1 : 0);
    },
  };
}
