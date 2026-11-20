// Real-time screenshot of the Flutter web build (CanvasKit needs real frames; headless --screenshot is unreliable).
// Usage: node tool/shot.mjs <url> <out.png> [waitMs=12000] [width=393] [height=852]
// Requires: google-chrome on PATH, Node >= 22 (built-in WebSocket).
import { spawn } from 'node:child_process';
import { writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const [url, out, waitMs = '12000', w = '393', h = '852'] = process.argv.slice(2);
if (!url || !out) { console.error('usage: node tool/shot.mjs <url> <out.png> [waitMs] [w] [h]'); process.exit(2); }
const port = 9300 + Math.floor(Math.random() * 500);
const chrome = spawn('google-chrome', [
  '--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--hide-scrollbars',
  `--remote-debugging-port=${port}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), 'shot-'))}`,
  `--window-size=${w},${h}`, 'about:blank',
], { stdio: 'ignore' });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const errors = [];
try {
  let target;
  for (let i = 0; i < 50 && !target; i++) {
    await sleep(200);
    try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page'); } catch {}
  }
  if (!target) throw new Error('chrome did not start');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((r) => ws.addEventListener('open', r, { once: true }));
  let id = 0; const pending = new Map();
  ws.addEventListener('message', (ev) => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) { pending.get(m.id)(m.result); pending.delete(m.id); }
    if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails?.exception?.description || m.params.exceptionDetails?.text);
    if (m.method === 'Runtime.consoleAPICalled') {
      const text = m.params.args.map((a) => a.value ?? a.description).join(' ');
      // Flutter prints framework errors (RenderFlex overflow, exceptions) via console.log in debug mode.
      if (m.params.type === 'error' || /overflowed|EXCEPTION CAUGHT|was thrown/.test(text)) errors.push(text);
    }
    // Headless device emulation artefact, not an app bug.
    if (errors.length && /ViewInsets cannot be negative/.test(errors[errors.length - 1])) errors.pop();
  });
  const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: +w, height: +h, deviceScaleFactor: 2, mobile: true });
  await send('Page.navigate', { url });
  await sleep(+waitMs);
  const shot = await send('Page.captureScreenshot', { format: 'png' });
  writeFileSync(out, Buffer.from(shot.data, 'base64'));
  if (errors.length) console.log('PAGE_ERRORS:\n' + errors.slice(0, 10).join('\n'));
  console.log('saved', out);
  ws.close();
} finally {
  chrome.kill('SIGKILL');
}
