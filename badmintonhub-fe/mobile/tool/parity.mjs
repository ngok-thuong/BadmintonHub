// Visual parity capture: prototype (HTML) vs Flutter web, same iPhone viewport, same scroll steps.
// Usage:
//   node tool/parity.mjs --flutter http://localhost:8092 --proto http://localhost:5500 --out /tmp/parity [--only home,calendar] [--frames 4]
// Then: python3 tool/parity_sheet.py /tmp/parity   → /tmp/parity/<name>.png (rows = scroll steps, left = prototype, right = Flutter)
//
// Both sides get an iPhone user agent (so the prototype disables its fake status bar and Flutter picks iOS chrome),
// 393×852 CSS px, DPR 2. Routes/prototype pages come from lib/core/router/ROUTES.md with sample params filled in.
import { spawn } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const args = Object.fromEntries(process.argv.slice(2).join(' ').split('--').filter(Boolean).map((s) => { const [k, ...v] = s.trim().split(/\s+/); return [k, v.join(' ') || true]; }));
const FLUTTER = args.flutter || 'http://localhost:8092';
const PROTO = args.proto || 'http://localhost:5500';
const OUT = args.out || '/tmp/parity';
const FRAMES = +(args.frames || 4);
const ONLY = args.only ? String(args.only).split(',') : null;
const W = 393, H = 852, STEP = 600;
const UA = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';
const PARAMS = { id: null, code: null, mid: 'QA', aid: 'AUD-88219' };
const fillRoute = (route) => route
  .replace(/^\/s\/:code/, '/s/8QXK2M').replace(/^\/c\/:code/, '/c/Q7SMSH')
  .replace(/^\/sessions\/:id/, '/sessions/tonight').replace(/^\/matches\/:id/, '/matches/tonight-1')
  .replace(/^\/clubs\/:id/, '/clubs/smashers-q7').replace(/^\/venues\/:id/, '/venues/tan-phong')
  .replace(/^\/posts\/:id/, '/posts/p1').replace(/^\/players\/:id/, '/players/HN')
  .replace(/:mid\/access$/, 'LN/access').replace(':mid', PARAMS.mid).replace(':aid', PARAMS.aid);

const here = dirname(fileURLToPath(import.meta.url));
const table = readFileSync(join(here, '../lib/core/router/ROUTES.md'), 'utf8')
  .split('\n').filter((l) => l.startsWith('| `/'))
  .map((l) => { const c = l.split('|').map((x) => x.trim().replace(/`/g, '')); return { route: c[1], cls: c[2], proto: c[4] }; });
const pairs = table.map((r) => ({ name: r.proto.replace('prototype/pages/', '').replace('.html', '').replace('/', '__'), route: fillRoute(r.route), proto: r.proto.replace('prototype/', '') }))
  .filter((p) => !ONLY || ONLY.some((o) => p.name.includes(o)));

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function withChrome(fn) {
  const port = 9400 + Math.floor(Math.random() * 400);
  const chrome = spawn('google-chrome', ['--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--hide-scrollbars',
    `--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), 'parity-'))}`, `--window-size=${W},${H}`, 'about:blank'], { stdio: 'ignore' });
  try {
    let target;
    for (let i = 0; i < 60 && !target; i++) { await sleep(200); try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch {} }
    const ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((r) => ws.addEventListener('open', r, { once: true }));
    let id = 0; const pending = new Map(); const errors = [];
    ws.addEventListener('message', (ev) => {
      const m = JSON.parse(ev.data);
      if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); }
      if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails?.exception?.description || m.params.exceptionDetails?.text);
      if (m.method === 'Runtime.consoleAPICalled') { const t = m.params.args.map((a) => a.value ?? a.description).join(' '); if (m.params.type === 'error' || /overflowed|EXCEPTION CAUGHT|was thrown/.test(t)) errors.push(t); }
    });
    const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
    await send('Runtime.enable');
    await send('Emulation.setUserAgentOverride', { userAgent: UA, platform: 'iPhone' });
    await send('Emulation.setDeviceMetricsOverride', { width: W, height: H, deviceScaleFactor: 2, mobile: true });
    await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    return await fn(send, errors);
  } finally { chrome.kill('SIGKILL'); }
}
const shot = async (send, file) => { const r = await send('Page.captureScreenshot', { format: 'png' }); writeFileSync(file, Buffer.from(r.data, 'base64')); };

for (const p of pairs) {
  const dir = join(OUT, p.name); mkdirSync(dir, { recursive: true });
  // prototype
  const protoErr = await withChrome(async (send, errors) => {
    await send('Page.navigate', { url: `${PROTO}/${p.proto}` }); await sleep(2500);
    await send('Runtime.evaluate', { expression: 'document.fonts.ready.then(() => true)', awaitPromise: true }); await sleep(1800);
    const h = (await send('Runtime.evaluate', { expression: 'document.documentElement.scrollHeight', returnByValue: true })).result.value || H;
    const frames = Math.min(FRAMES, Math.max(1, Math.ceil((h - H) / STEP) + 1));
    for (let i = 0; i < frames; i++) {
      if (i) { await send('Runtime.evaluate', { expression: `window.scrollTo(0, ${i * STEP})` }); await sleep(1300); }
      await shot(send, join(dir, `proto_${i}.png`));
    }
    writeFileSync(join(dir, 'frames.txt'), String(frames));
    return errors;
  });
  const frames = +readFileSync(join(dir, 'frames.txt'), 'utf8');
  // flutter
  const flErr = await withChrome(async (send, errors) => {
    await send('Page.navigate', { url: `${FLUTTER}/#${p.route}` }); await sleep(+(args.wait || 14000));
    for (let i = 0; i < frames; i++) {
      if (i) {
        // Slow touch drag of exactly STEP px, then hold before release → no fling, 1:1 scroll (iOS physics included).
        const x = W / 2, y0 = H * 0.85, y1 = y0 - STEP, n = 30;
        await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y: y0 }] });
        for (let k = 1; k <= n; k++) { await send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: y0 + (y1 - y0) * k / n }] }); await sleep(16); }
        await sleep(350);
        await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
        await sleep(1500);
      }
      await shot(send, join(dir, `flutter_${i}.png`));
    }
    return errors;
  });
  writeFileSync(join(dir, 'meta.json'), JSON.stringify({ ...p, frames, protoErrors: protoErr, flutterErrors: flErr }, null, 2));
  console.log(`${p.name}: ${frames} frame(s)${flErr.length ? ` · FLUTTER ERRORS: ${flErr.length}` : ''}`);
}
