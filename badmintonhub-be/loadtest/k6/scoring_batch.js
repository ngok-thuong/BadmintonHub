// Live scoring batch: every VU owns one live match (fixtures.matches[VU-1]) and posts batches of
// events with consecutive `seq`. A batch is N points followed by N undos, so the score returns
// to where it started and the match never finishes however long the test runs. Re-posting the
// first batch must be answered as duplicates (idempotency, I-09).
// Run `python -m loadtest.setup_fixtures` again before each run: `seq` starts at 1 per match.
import http from 'k6/http';
import { sleep } from 'k6';
import { Counter } from 'k6/metrics';
import { API, authHeaders, check, fixtures, uuid4 } from './lib.js';

const eventsSent = new Counter('bh_score_events');
const BATCH_POINTS = Number(__ENV.BATCH_POINTS || 3); // 2 x BATCH_POINTS events per request
const VUS = Math.min(Number(__ENV.VUS || 5), fixtures.matches.length);

export const options = {
  scenarios: {
    scoring: { executor: 'constant-vus', vus: VUS, duration: __ENV.DURATION || '30s' },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    'http_req_duration{name:POST /matches/{id}/events}': ['p(95)<400', 'p(99)<900'],
    checks: ['rate>0.99'],
  },
};

let seq = 0; // per VU: every VU has its own JS runtime

function batch() {
  const evs = [];
  for (let i = 0; i < BATCH_POINTS; i++) {
    evs.push({ client_event_id: uuid4(), seq: ++seq, kind: 'point', team: i % 2 ? 'B' : 'A' });
  }
  for (let i = 0; i < BATCH_POINTS; i++) {
    evs.push({ client_event_id: uuid4(), seq: ++seq, kind: 'undo' });
  }
  return evs;
}

export default function () {
  const m = fixtures.matches[(__VU - 1) % fixtures.matches.length];
  const h = authHeaders(m.token);
  const url = `${API}/matches/${m.match_id}/events`;
  const evs = batch();
  const r = http.post(url, JSON.stringify({ events: evs }), {
    headers: h,
    tags: { name: 'POST /matches/{id}/events' },
  });
  const ok = check(r, {
    'batch 200': (x) => x.status === 200,
    'all accepted': (x) => x.status === 200 && x.json('accepted').length === evs.length,
  });
  if (ok) eventsSent.add(evs.length);
  else console.warn(`batch rejected (${r.status}): ${String(r.body).slice(0, 300)}`);

  if (__ITER === 0 && ok) {
    // replay the very same batch: every event is a duplicate, nothing new is stored
    const d = http.post(url, JSON.stringify({ events: evs }), {
      headers: h,
      tags: { name: 'POST /matches/{id}/events (replay)' },
    });
    check(d, { 'replay duplicates': (x) => x.status === 200 && x.json('duplicates').length === evs.length });
  }
  sleep(0.2);
}
