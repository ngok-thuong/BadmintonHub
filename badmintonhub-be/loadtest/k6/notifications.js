// Notifications: list (first page + cursor page) and unread-count, the calls the app makes
// on every foreground and for the badge. Tokens are minted once in setup().
import http from 'k6/http';
import { sleep } from 'k6';
import { API, authHeaders, check, loginUsers } from './lib.js';

export const options = {
  scenarios: {
    notifications: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: JSON.parse(
        __ENV.STAGES || '[{"duration":"10s","target":20},{"duration":"20s","target":20},{"duration":"5s","target":0}]',
      ),
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{name:GET /me/notifications}': ['p(95)<250', 'p(99)<600'],
    'http_req_duration{name:GET /me/notifications/unread-count}': ['p(95)<150'],
    checks: ['rate>0.99'],
  },
};

export function setup() {
  return { tokens: loginUsers(Number(__ENV.USERS || 20)) };
}

export default function (data) {
  const h = authHeaders(data.tokens[(__VU - 1) % data.tokens.length]);
  const page = http.get(`${API}/me/notifications?limit=20`, { headers: h, tags: { name: 'GET /me/notifications' } });
  check(page, { 'list 200': (r) => r.status === 200 });
  const cursor = page.status === 200 ? page.json('next_cursor') : null;
  if (cursor) {
    const p2 = http.get(`${API}/me/notifications?limit=20&cursor=${encodeURIComponent(cursor)}`, {
      headers: h,
      tags: { name: 'GET /me/notifications' },
    });
    check(p2, { 'page 2 200': (r) => r.status === 200 });
  }
  const unread = http.get(`${API}/me/notifications/unread-count`, {
    headers: h,
    tags: { name: 'GET /me/notifications/unread-count' },
  });
  check(unread, { 'unread 200': (r) => r.status === 200 });
  sleep(0.3);
}
