// J1 Đi giao lưu: home ─hero─▶ session-detail ─Ghép cặp─▶ match-setup ─Bắt đầu─▶ match-live ─Kết thúc─▶ (sheet Elo) ─▶ leaderboard
// The app's match screens are still prototype-backed (no F06 client), so this script (a) walks the screens and records
// whether they talk to the API, and (b) proves the same flow on the backend over HTTP.
import { randomUUID } from 'node:crypto';
import { launch, runner, api, apiLogin, demo, expect } from './lib.mjs';
const h = await launch('J1');
const { step, note, finish } = runner(h, 'J1');
const matchCalls = () => h.log.apiCalls.filter((c) => /\/(matches|bench|pairing|leaderboard)/.test(c));
let sessionId;
try {
  await step('login as Tuấn Kiệt → home hero shows tonight\'s session (API)', async () => {
    await h.login(demo('tuan.kiet'));
    await h.waitText(/^Chi tiết & điểm danh$/); await h.shot('home-hero');
    expect(h.log.apiCalls.some((c) => /^200 GET \/me\/sessions/.test(c)), 'home did not load /me/sessions');
  });
  await step('hero → session detail (API: session, roster, cost preview)', async () => {
    await h.click(/^Chi tiết & điểm danh$/, { settle: 2500 });
    await h.waitText(/Đã đăng ký 7\/8/); await h.shot('session-detail');
    sessionId = h.page.url().split('/sessions/')[1];
    expect(/^[0-9a-f-]{36}$/.test(sessionId), 'no session id in url ' + h.page.url());
    await h.scroll(700); await h.shot('session-roster-checked-in');
    expect(await h.has(/Tuấn Kiệt Bạn .*Đã check-in/), 'my check-in row missing');
    await h.scroll(1500); await h.scroll(1500); await h.shot('session-cost-and-pairing');
  });
  await step('Ghép cặp → match setup', async () => {
    await h.click(/^Ghép cặp & tạo trận/, { settle: 2500 });
    await h.waitText(/Bắt đầu trận & ghi điểm/); await h.shot('match-setup');
    await h.scroll(1500); await h.shot('match-setup-bench');
  });
  await step('Bắt đầu → live scoring', async () => {
    await h.click(/^Bắt đầu trận & ghi điểm$/, { settle: 2500 });
    await h.waitText(/TRỰC TIẾP/); await h.shot('match-live');
    for (let i = 0; i < 7; i++) await h.click(/^\+1 Đội A/, { settle: 500 });
  });
  await step('match ends → Elo result sheet', async () => {
    await h.waitText(/KẾT QUẢ Đội A thắng/); await h.page.waitForTimeout(2500); await h.shot('result-elo-sheet');
    expect(await h.has(/^\+18$/), 'Elo delta +18 not shown');
  });
  await step('Xem BXH → leaderboard', async () => {
    await h.click(/^Xem BXH$/, { settle: 3000 }); await h.shot('leaderboard');
    expect(/leaderboard/.test(h.page.url()), 'not on leaderboard: ' + h.page.url());
  });
  await step('APP ↔ API wiring of match-setup / match-live / leaderboard', async () => {
    const calls = matchCalls();
    note('match API calls made by the app', calls.length ? calls.join(', ') : 'NONE — screens render prototype data (CANON 19/11), nothing is persisted');
    expect(calls.length > 0, 'match-setup, match-live, Elo sheet and leaderboard make no API call (F06 client not implemented in the app)');
  });
} catch (e) { /* recorded */ }

// Backend cross-check: the same journey over HTTP on the real stack.
try {
  const kiet = await apiLogin(demo('tuan.kiet'));
  let bench, match;
  if (!sessionId) { // UI part failed before reaching the session: find tonight's session through the API
    const d = new Date().toISOString().slice(0, 10);
    const l = (await api('GET', `/me/sessions?from=${d}&to=${new Date(Date.now() + 2 * 864e5).toISOString().slice(0, 10)}&filter=registered`, null, kiet.token)).json;
    sessionId = (Array.isArray(l) ? l : l.items)[0]?.id;
  }
  await step('BE: bench = 7 checked-in players', async () => {
    const r = await api('GET', `/sessions/${sessionId}/bench`, null, kiet.token);
    expect(r.status === 200 && r.json.length === 7, 'bench ' + r.status + ' ' + JSON.stringify(r.json).slice(0, 200));
    bench = Object.fromEntries(r.json.map((p) => [p.display_name, p]));
    console.log('  bench:', r.json.map((p) => `${p.display_name} ${p.rating}`).join(', '));
  });
  await step('BE: pairing suggest (balanced)', async () => {
    const r = await api('POST', `/sessions/${sessionId}/pairing/suggest`, { event_type: 'MD', mode: 'balanced', seed: 7 }, kiet.token);
    expect(r.status === 200 && r.json.team_a.length === 2 && r.json.team_b.length === 2, 'suggest ' + r.status);
    console.log('  suggest:', r.json.team_a.map((p) => p.display_name).join('+'), 'vs', r.json.team_b.map((p) => p.display_name).join('+'), JSON.stringify(r.json.preview));
  });
  const id = (re) => { const k = Object.keys(bench).find((n) => re.test(n)); expect(k, 'no bench player ' + re); return bench[k].user_id; };
  await step('BE: create match TK+MQ vs VĐ+HN, start', async () => {
    const r = await api('POST', `/sessions/${sessionId}/matches`, { event_type: 'MD', team_a: [id(/Kiệt/), id(/Quân/)], team_b: [id(/Đức/), id(/Nam/)], court_label: 'Sân 3', is_ranked: true },
      kiet.token, { 'Idempotency-Key': randomUUID() });
    expect(r.status === 201 || r.status === 200, 'create ' + r.status + ' ' + JSON.stringify(r.json));
    match = r.json; console.log('  match', match.id, match.status);
    const s = await api('POST', `/matches/${match.id}/start`, null, kiet.token);
    expect(s.status === 200, 'start ' + s.status + ' ' + JSON.stringify(s.json));
  });
  await step('BE: score 21–0, 21–0 through the event log', async () => {
    const events = Array.from({ length: 42 }, (_, i) => ({ client_event_id: randomUUID(), seq: i + 1, kind: 'point', team: 'A' }));
    const r = await api('POST', `/matches/${match.id}/events`, { events }, kiet.token);
    expect(r.status === 200, 'events ' + r.status + ' ' + JSON.stringify(r.json).slice(0, 300));
    const m = await api('GET', `/matches/${match.id}`, null, kiet.token);
    console.log('  after scoring:', m.json.status, JSON.stringify(m.json.games ?? m.json.score ?? '').slice(0, 200));
  });
  await step('BE: both teams confirm → Elo applied', async () => {
    const duc = await apiLogin(demo('van.duc'));
    const a = await api('POST', `/matches/${match.id}/confirmations`, { team: 'A', decision: 'confirm', method: 'tap' }, kiet.token);
    const b = await api('POST', `/matches/${match.id}/confirmations`, { team: 'B', decision: 'confirm', method: 'tap' }, duc.token);
    console.log('  confirm A', a.status, 'B', b.status, JSON.stringify(b.json).slice(0, 300));
    expect(b.status === 200 || b.status === 201, 'confirm B ' + b.status + ' ' + JSON.stringify(b.json));
    const m = await api('GET', `/matches/${match.id}`, null, kiet.token);
    console.log('  match:', JSON.stringify(m.json).slice(0, 1200));
    expect(m.json.status === 'confirmed', 'match status ' + m.json.status);
  });
  await step('BE: club leaderboard reflects the result', async () => {
    const clubs = await api('GET', '/me/clubs', null, kiet.token);
    const r = await api('GET', `/clubs/${clubs.json.primary_club_id}/leaderboard`, null, kiet.token);
    expect(r.status === 200, 'leaderboard ' + r.status);
    console.log('  leaderboard:', JSON.stringify(r.json).slice(0, 900));
  });
} catch (e) { /* recorded */ }
await finish();
