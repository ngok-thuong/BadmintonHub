// J1 Đi giao lưu: home ─hero─▶ session-detail ─Ghép cặp─▶ match-setup ─Bắt đầu─▶ match-live ─Kết thúc─▶ (sheet Elo) ─▶ leaderboard
// Everything runs in the app on the real stack: bench + pairing from the API, the match is created and started by
// the app, every point goes through the live-scoring outbox (one stretch with the network cut), both teams confirm
// (Tuấn Kiệt in the result sheet, Văn Đức from his notification in a second browser), Elo and the leaderboard are
// read back from the server. Seed with `--tonight HH:MM --check-in`, HH:MM less than 30 minutes ahead.
import { launch, runner, api, apiLogin, demo, expect } from './lib.mjs';
const h = await launch('J1');
const { step, note, finish } = runner(h, 'J1');
const ok = (re) => h.log.apiCalls.some((c) => /^2\d\d /.test(c) && re.test(c));
const seen = async (hh, re) => (await hh.has(re)) || (await hh.hasAny(re));
const waitSeen = async (hh, re, ms = 15000) => {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) { if (await seen(hh, re)) return; await hh.page.waitForTimeout(400); }
  throw new Error('timeout waiting for ' + re + '; visible: ' + (await hh.texts()).slice(0, 30).join(' | '));
};
const count = (re) => h.log.apiCalls.filter((c) => re.test(c)).length;
let sessionId, matchId, clubId;
const tapA = async (n, settle = 450) => { for (let i = 0; i < n; i++) await h.click(/^\+1 Đội A/, { settle }); };
try {
  await step('login as Tuấn Kiệt → home hero shows tonight\'s session (API)', async () => {
    await h.login(demo('tuan.kiet'));
    await h.waitText(/^Chi tiết & điểm danh$/); await h.shot('home-hero');
    expect(ok(/GET \/me\/sessions/), 'home did not load /me/sessions');
  });
  await step('hero → session detail: 7/8, everyone checked in, cost preview (API)', async () => {
    await h.click(/^Chi tiết & điểm danh$/, { settle: 2500 });
    await h.waitText(/Đã đăng ký 7\/8/); await h.shot('session-detail');
    sessionId = h.page.url().split('/sessions/')[1];
    expect(/^[0-9a-f-]{36}$/.test(sessionId), 'no session id in url ' + h.page.url());
    await h.scroll(700); await h.shot('session-roster-checked-in');
    expect(await h.has(/Tuấn Kiệt Bạn .*Đã check-in/), 'my check-in row missing');
    await h.scroll(1500); await h.scroll(1500); await h.shot('session-cost-and-pairing');
  });
  await step('Ghép cặp & tạo trận → match setup with the real bench (GET /bench)', async () => {
    await h.click(/^Ghép cặp & tạo trận/, { settle: 3000 });
    await h.waitText(/Bắt đầu trận & ghi điểm/);
    expect(ok(new RegExp(`GET /sessions/${sessionId}/bench`)), 'setup did not load the bench');
    await waitSeen(h, /7\/8 đã check-in/);
    await h.shot('match-setup');
    await h.scroll(900); await h.shot('match-setup-bench');
    await waitSeen(h, /VĐ Văn Đức/); await waitSeen(h, /HN Hải Nam/);
  });
  await step('chọn 4 người (TK, MQ, VĐ, HN) rồi Ghép cặp tự động → server chia TK + MQ vs VĐ + HN, 43% / 57% (POST /pairing/suggest)', async () => {
    // With all 5 men free, §3.1 picks the best 4 overall (MH joins, d = 8). The CANON line-up comes from locking
    // tonight's four and letting the server choose their split (d = 47, F06 §3.1 table).
    for (const re of [/^KS Bạn 1\.420/, /^MQ Minh Quân/, /^VĐ Văn Đức/, /^HN Hải Nam/]) await h.click(re, { settle: 700 });
    await h.shot('match-setup-picked');
    await h.click(/^Ghép cặp tự động$/, { settle: 2500 });
    expect(ok(/POST \/sessions\/[^/]+\/pairing\/suggest/), 'no pairing/suggest call');
    await h.scroll(-3000); await h.page.waitForTimeout(1500);
    await h.shot('match-setup-paired');
    const t = [...(await h.texts()), ...(await h.allTexts())].join(' | ');
    expect(/43%.*57%/.test(t) && /Chênh 47 Elo TB/.test(t), 'win chances 43/57 not shown: ' + t.slice(0, 900));
    await h.scroll(700); await h.shot('match-setup-forecast');
    expect(await seen(h, /\+18/), 'forecast +18 not shown');
  });
  await step('Bắt đầu trận & ghi điểm → match created and started (POST /matches, /start)', async () => {
    await h.click(/^Bắt đầu trận & ghi điểm$/, { settle: 3500 });
    await h.waitText(/TRỰC TIẾP/);
    // context.push does not rewrite the browser URL: the id comes from the app's own start call.
    const start = h.log.apiCalls.find((c) => /^2\d\d POST \/matches\/[0-9a-f-]{36}\/start/.test(c));
    matchId = start?.split('/matches/')[1].split('/')[0];
    expect(/^[0-9a-f-]{36}$/.test(matchId || ''), 'no POST /matches/{id}/start in ' + h.log.apiCalls.slice(-6).join(', '));
    expect(ok(/POST \/sessions\/[^/]+\/matches$/), 'no POST /sessions/{id}/matches');
    expect(ok(new RegExp(`POST /matches/${matchId}/start`)), 'no POST /matches/{id}/start');
    await h.shot('match-live');
  });
  await step('ghi điểm: +1, Hoàn tác, game 1 21–0 (POST /matches/{id}/events)', async () => {
    await h.click(/^\+1 Đội B/, { settle: 900 });
    await h.click(/^Hoàn tác$/, { settle: 1200 });
    await tapA(11); await h.page.waitForTimeout(800); await h.shot('match-live-interval-11');
    await tapA(10); await h.page.waitForTimeout(1500); await h.shot('match-live-game1-won');
    expect(ok(new RegExp(`POST /matches/${matchId}/events`)), 'no events posted');
    const m = await api('GET', `/matches/${matchId}`, null, (await apiLogin(demo('tuan.kiet'))).token);
    console.log('  server after game 1:', m.json.status, JSON.stringify(m.json.games), 'last_seq', m.json.last_seq);
    expect(m.json.games.length === 1 && m.json.games[0].a === 21 && m.json.games[0].b === 0, 'server game 1 is not 21–0');
    expect(m.json.last_seq === 23, 'expected last_seq 23 (B, undo, 21×A) got ' + m.json.last_seq);
  });
  await step('mất mạng giữa trận: điểm vẫn ghi, nhãn "Đang offline · N điểm chờ đồng bộ", có mạng lại thì đồng bộ', async () => {
    const before = count(new RegExp(`POST /matches/${matchId}/events`));
    await h.ctx.setOffline(true);
    await tapA(3, 700); await h.page.waitForTimeout(1200);
    await h.waitText(/Đang offline · \d+ điểm chờ đồng bộ/, 10000);
    await h.shot('match-live-offline');
    await h.ctx.setOffline(false);
    await tapA(1, 1500);
    const t0 = Date.now();
    while (await h.has(/Đang offline/)) { if (Date.now() - t0 > 20000) throw new Error('still offline after reconnect'); await h.page.waitForTimeout(500); }
    const m = await api('GET', `/matches/${matchId}`, null, (await apiLogin(demo('tuan.kiet'))).token);
    console.log('  server after reconnect: last_seq', m.json.last_seq, 'state', JSON.stringify(m.json.state && { a: m.json.state.score_a, b: m.json.state.score_b }));
    expect(m.json.last_seq === 27, 'expected last_seq 27 after the offline stretch, got ' + m.json.last_seq);
    note('offline', `${count(new RegExp(`POST /matches/${matchId}/events`)) - before} event POSTs around the offline stretch, server caught up to seq 27`);
  });
  await step('game 2 → hết trận → sheet Kết quả: Đội A thắng 2–0, Elo dự kiến +18 / −18', async () => {
    await tapA(17);
    await h.waitText(/Đội A thắng 2–0/, 20000); await h.page.waitForTimeout(2500);
    await h.shot('result-elo-sheet');
    expect(await h.has(/Elo dự kiến/), 'expected-Elo caption missing');
    expect(await h.has(/^\+18$/) && await h.has(/^−18$/), 'Elo delta ±18 not shown');
  });
  await step('Tuấn Kiệt xác nhận cho đội A (POST /confirmations)', async () => {
    await h.click(/^Xác nhận kết quả$/, { settle: 2500 });
    expect(ok(new RegExp(`POST /matches/${matchId}/confirmations`)), 'no confirmation call');
    await h.waitText(/Kiệt Smash đã xác nhận \(đội A\)/); await h.shot('result-confirmed-A');
  });
  // Second person: Văn Đức (team B) confirms from the notification centre in his own browser.
  const d = await launch('J1', h.shots);
  await step('Văn Đức: thông báo "Xác nhận kết quả trận" → Xác nhận (POST /me/notifications/{id}/actions/confirm)', async () => {
    await d.login(demo('van.duc'));
    await d.go('/notifications'); await d.page.waitForTimeout(2000);
    await waitSeen(d, /Xác nhận kết quả trận/, 20000); await d.shot('vanduc-notification');
    await d.click(/^Xác nhận$/, { settle: 3000 });
    expect(d.log.apiCalls.some((c) => /^2\d\d POST \/me\/notifications\/[^/]+\/actions\/confirm/.test(c)), 'no notification action call: ' + d.log.apiCalls.slice(-5).join(', '));
    await d.shot('vanduc-confirmed');
    await d.click(/^Xem$/, { settle: 4000 });
    await d.waitText(/Elo đã cập nhật/, 15000); await d.page.waitForTimeout(2000); await d.shot('vanduc-result-elo');
    expect(await d.has(/^−18$/), 'Văn Đức should see −18');
  });
  await d.browser.close();
  h.renumber(d.shots);
  await step('sheet của Tuấn Kiệt tự cập nhật (WebSocket match:{id}): Elo đã cập nhật 1.420 → 1.438, lên Vàng I', async () => {
    await h.waitText(/Elo đã cập nhật/, 15000); await h.page.waitForTimeout(2500);
    await h.shot('result-elo-applied');
    expect(await h.has(/Hai đội đã xác nhận/), 'both-confirmed line missing');
    expect(await seen(h, /Bạn lên hạng Vàng I!/), 'tier-up banner missing');
  });
  await step('Xem BXH → leaderboard thật: Kiệt Smash 1.438, Vàng I (GET /clubs/{id}/leaderboard)', async () => {
    await h.click(/^Xem BXH$/, { settle: 3500 });
    expect(/\/clubs\/[0-9a-f-]{36}\/leaderboard/.test(h.page.url()), 'not on the real club leaderboard: ' + h.page.url());
    clubId = h.page.url().split('/clubs/')[1].split('/')[0];
    await h.waitText(/Bảng xếp hạng Elo/);
    expect(ok(new RegExp(`GET /clubs/${clubId}/leaderboard`)), 'no leaderboard call');
    await h.page.waitForTimeout(2500); await h.shot('leaderboard');
    const t = [...(await h.texts()), ...(await h.allTexts())].join(' | ');
    expect(/1\.438/.test(t), 'TK 1.438 not on the leaderboard: ' + t.slice(0, 800));
    await h.scroll(900); await h.shot('leaderboard-list');
    await h.scroll(1500); await h.shot('leaderboard-ladder');
  });
} catch (e) { /* recorded */ }

// Server check of what the app did.
try {
  await step('BE: match confirmed, rating_after/delta ±18 on 4 players, events from the app', async () => {
    expect(matchId, 'the app never created a match');
    const kiet = await apiLogin(demo('tuan.kiet'));
    const m = await api('GET', `/matches/${matchId}`, null, kiet.token);
    const p = Object.fromEntries(m.json.participants.map((x) => [x.display_name, x]));
    p['Tuấn Kiệt'] = p['Kiệt Smash'];
    console.log('  match', m.json.status, JSON.stringify(m.json.games), m.json.participants.map((x) => `${x.display_name} ${x.rating_before}→${x.rating_after} (${x.delta})`).join(', '));
    expect(m.json.status === 'confirmed', 'status ' + m.json.status);
    expect(p['Tuấn Kiệt'].rating_after === 1438 && p['Văn Đức'].rating_after === 1320, 'Elo not applied as F06 §UC-06-06');
    const ev = await api('GET', `/matches/${matchId}/events`, null, kiet.token);
    const kinds = ev.json.reduce((a, e) => ({ ...a, [e.kind]: (a[e.kind] || 0) + 1 }), {});
    console.log('  event log kinds:', JSON.stringify(kinds));
    expect(kinds.undo === 1 && kinds.match_end === 1, 'event log should hold 1 undo and 1 match_end');
  });
} catch (e) { /* recorded */ }
note('F06 API calls by the app', h.log.apiCalls.filter((c) => /\/(matches|bench|pairing|leaderboard|confirmations)/.test(c)).length + ' calls, errors: ' + JSON.stringify(h.log.apiErrors));
await finish();
