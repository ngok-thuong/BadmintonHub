// Auth: password login -> /auth/me -> refresh -> logout. Argon2id verification is deliberately
// CPU heavy, so this is the scenario that saturates the API worker first.
import http from 'k6/http';
import { sleep } from 'k6';
import { API, JSON_HEADERS, authHeaders, check, fixtures, login } from './lib.js';

export const options = {
  scenarios: {
    auth: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: JSON.parse(
        __ENV.STAGES || '[{"duration":"10s","target":5},{"duration":"20s","target":5},{"duration":"5s","target":0}]',
      ),
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{name:POST /auth/password/login}': ['p(95)<1500'],
    'http_req_duration{name:GET /auth/me}': ['p(95)<300'],
    'http_req_duration{name:POST /auth/refresh}': ['p(95)<800'],
    checks: ['rate>0.99'],
  },
};

export default function () {
  const email = fixtures.emails[(__VU + __ITER) % fixtures.emails.length];
  const r = login(email);
  if (!check(r, { 'login 200': (x) => x.status === 200 })) return;
  const { access_token: at, refresh_token: rt } = r.json();

  const me = http.get(`${API}/auth/me`, { headers: authHeaders(at), tags: { name: 'GET /auth/me' } });
  check(me, { 'me 200': (x) => x.status === 200 });

  const rf = http.post(`${API}/auth/refresh`, JSON.stringify({ refresh_token: rt }), {
    headers: JSON_HEADERS,
    tags: { name: 'POST /auth/refresh' },
  });
  check(rf, { 'refresh 200': (x) => x.status === 200 });
  const at2 = rf.status === 200 ? rf.json('access_token') : at;
  const rt2 = rf.status === 200 ? rf.json('refresh_token') : rt;

  const lo = http.post(`${API}/auth/logout`, JSON.stringify({ refresh_token: rt2 }), {
    headers: authHeaders(at2),
    tags: { name: 'POST /auth/logout' },
  });
  check(lo, { 'logout 204': (x) => x.status === 204 });
  sleep(0.5);
}
