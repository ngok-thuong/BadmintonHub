// Playwright harness for the Flutter web build. Flutter paints to a canvas; accessibility (semantics) is switched on so the
// DOM carries labels we can click / read, while screenshots capture the real rendered frame.
import { createRequire } from 'node:module';
import { mkdirSync } from 'node:fs';
const require = createRequire('/tmp/bh-pw/');
const { chromium } = require('playwright-core');
export const WEB = 'http://127.0.0.1:8192';
export const API = 'http://127.0.0.1:8110/api/v1';
export const PASSWORD = 'SmashClub@2026';

export async function launch(journey) {
  const out = new URL('../../e2e-artifacts/' + journey + '/', import.meta.url).pathname;
  mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', headless: true,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--no-sandbox'] });
  const ctx = await browser.newContext({ viewport: { width: 393, height: 852 }, deviceScaleFactor: 1, timezoneId: 'Asia/Ho_Chi_Minh' });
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
  let n = 0;
  const h = {
    browser, ctx, page, log, out,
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
    async has(re) { return (await h.texts()).some((t) => re.test(t)); },
    async waitText(re, ms = 15000) {
      const t0 = Date.now();
      while (Date.now() - t0 < ms) { if (await h.has(re)) return true; await page.waitForTimeout(300); }
      throw new Error('timeout waiting for text ' + re + '; visible: ' + (await h.texts()).slice(0, 40).join(' | '));
    },
    // Click the smallest semantics node whose label matches.
    async click(re, opts = {}) {
      await h.waitText(re, opts.timeout ?? 15000);
      const els = await page.locator('flt-semantics').all();
      let best = null;
      for (const e of els) {
        const t = ((await e.getAttribute('aria-label')) || (await e.textContent()) || '').trim().replace(/\s+/g, ' ');
        if (!re.test(t)) continue;
        const b = await e.boundingBox();
        if (!b || b.width < 2) continue;
        // pick:'last' = the lowest match on screen (e.g. a CTA button sharing its label with the page title)
        const better = !best || (opts.pick === 'last' ? b.y > best.b.y : b.width * b.height < best.b.width * best.b.height);
        if (better) best = { e, b };
      }
      if (!best) throw new Error('no clickable ' + re);
      await page.mouse.click(best.b.x + best.b.width / 2, best.b.y + best.b.height / 2);
      await page.waitForTimeout(opts.settle ?? 800);
    },
    async tap(x, y, settle = 600) { await page.mouse.click(x, y); await page.waitForTimeout(settle); },
    async type(text) { await page.keyboard.type(text, { delay: 15 }); await page.waitForTimeout(300); },
  };
  return h;
}

export async function api(method, path, body, token) {
  const r = await fetch(API + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: r.status, json: await r.json().catch(() => null) };
}
