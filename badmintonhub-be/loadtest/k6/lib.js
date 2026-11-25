// Shared helpers for the BadmintonHub k6 scripts. See docs/backend/LOADTEST.md.
import http from 'k6/http';
import { check, fail } from 'k6';

export const BASE = __ENV.BASE_URL || 'http://127.0.0.1:8010';
export const API = `${BASE}/api/v1`;
export const WS_URL = (__ENV.WS_URL || BASE.replace(/^http/, 'ws')) + '/api/v1/ws';

// Written by `python -m loadtest.setup_fixtures` (must exist before `k6 run`).
export const fixtures = JSON.parse(open('../fixtures.json'));

export const JSON_HEADERS = { 'Content-Type': 'application/json' };

export function uuid4() {
  // RFC 4122 v4 from Math.random: collision-free enough for load-test ids.
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16);
  });
}

export function authHeaders(token, extra) {
  return Object.assign({ Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, extra || {});
}

export function login(email) {
  return http.post(
    `${API}/auth/password/login`,
    JSON.stringify({ email, password: fixtures.password }),
    { headers: JSON_HEADERS, tags: { name: 'POST /auth/password/login' } },
  );
}

// Logs `n` fixture users in once (setup() phase); returns their access tokens.
export function loginUsers(n) {
  const tokens = [];
  for (let i = 0; i < Math.min(n, fixtures.emails.length); i++) {
    const r = login(fixtures.emails[i]);
    if (r.status !== 200) fail(`setup login failed for ${fixtures.emails[i]}: ${r.status} ${r.body}`);
    tokens.push(r.json('access_token'));
  }
  return tokens;
}

export { check };
