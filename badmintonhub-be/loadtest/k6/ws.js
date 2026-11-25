// WebSocket: connect -> auth frame -> auth_ok -> ping/pong -> hold -> close.
import { WebSocket } from 'k6/websockets';
import { Counter, Trend } from 'k6/metrics';
import { WS_URL, check, loginUsers } from './lib.js';

const authMs = new Trend('bh_ws_auth_ok_ms', true);
const pongMs = new Trend('bh_ws_pong_ms', true);
const failures = new Counter('bh_ws_failures');
const HOLD_MS = Number(__ENV.WS_HOLD_MS || 5000);

export const options = {
  scenarios: {
    ws: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: JSON.parse(
        __ENV.STAGES || '[{"duration":"10s","target":50},{"duration":"20s","target":50},{"duration":"5s","target":0}]',
      ),
    },
  },
  thresholds: {
    bh_ws_failures: ['count==0'],
    bh_ws_auth_ok_ms: ['p(95)<500'],
    bh_ws_pong_ms: ['p(95)<200'],
    checks: ['rate>0.99'],
  },
};

export function setup() {
  return { tokens: loginUsers(Number(__ENV.USERS || 20)) };
}

export default function (data) {
  const token = data.tokens[(__VU - 1) % data.tokens.length];
  const ws = new WebSocket(WS_URL);
  let t0 = 0;
  let authed = false;
  let pingAt = 0;
  let closed = false;

  ws.addEventListener('open', () => {
    t0 = Date.now();
    ws.send(JSON.stringify({ type: 'auth', token }));
  });
  ws.addEventListener('message', (ev) => {
    const m = JSON.parse(ev.data);
    if (m.type === 'auth_ok') {
      authed = true;
      authMs.add(Date.now() - t0);
      pingAt = Date.now();
      ws.send(JSON.stringify({ type: 'ping' }));
    } else if (m.type === 'pong') {
      pongMs.add(Date.now() - pingAt);
    } else if (m.type === 'error') {
      failures.add(1);
    }
  });
  ws.addEventListener('error', () => failures.add(1));
  ws.addEventListener('close', () => {
    closed = true;
  });

  // hold the socket open, then verify and close
  const holdUntil = Date.now() + HOLD_MS;
  const timer = setInterval(() => {
    if (Date.now() < holdUntil && !closed) return;
    clearInterval(timer);
    check(null, { 'ws authenticated': () => authed });
    if (!authed) failures.add(1);
    if (!closed) ws.close();
  }, 100);
}
