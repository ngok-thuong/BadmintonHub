// Fund top-up: create payment intent (Idempotency-Key; replaying the same key must return the
// same intent), read it, cancel it. No money moves here (no bank webhook): intents only.
import http from 'k6/http';
import { sleep } from 'k6';
import { API, authHeaders, check, fixtures, loginUsers, uuid4 } from './lib.js';

export const options = {
  scenarios: {
    topup: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: JSON.parse(
        __ENV.STAGES || '[{"duration":"10s","target":10},{"duration":"20s","target":10},{"duration":"5s","target":0}]',
      ),
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{name:POST /funds/{id}/payment-intents}': ['p(95)<500', 'p(99)<1000'],
    'http_req_duration{name:GET /payment-intents/{id}}': ['p(95)<250'],
    checks: ['rate>0.99'],
  },
};

export function setup() {
  return { tokens: loginUsers(Number(__ENV.USERS || 20)) };
}

export default function (data) {
  const token = data.tokens[(__VU - 1) % data.tokens.length];
  const key = uuid4();
  const body = JSON.stringify({ amount: 50000 + (__ITER % 10) * 10000 });
  const url = `${API}/funds/${fixtures.fund_id}/payment-intents`;
  const hdr = authHeaders(token, { 'Idempotency-Key': key });

  const r = http.post(url, body, { headers: hdr, tags: { name: 'POST /funds/{id}/payment-intents' } });
  if (!check(r, { 'intent 201': (x) => x.status === 201 })) return;
  const id = r.json('id');

  // same key + same body -> replay of the stored response, not a second intent
  const replay = http.post(url, body, {
    headers: hdr,
    tags: { name: 'POST /funds/{id}/payment-intents (replay)' },
  });
  check(replay, { 'replay same id': (x) => x.status < 300 && x.json('id') === id });

  const g = http.get(`${API}/payment-intents/${id}`, {
    headers: authHeaders(token),
    tags: { name: 'GET /payment-intents/{id}' },
  });
  check(g, { 'get 200': (x) => x.status === 200 });

  // cancel so one user can keep creating intents
  const c = http.post(`${API}/payment-intents/${id}/cancel`, null, {
    headers: authHeaders(token),
    tags: { name: 'POST /payment-intents/{id}/cancel' },
  });
  check(c, { 'cancel 200': (x) => x.status === 200 });
  sleep(0.3);
}
