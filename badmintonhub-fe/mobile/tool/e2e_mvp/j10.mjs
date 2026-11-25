// J10 Mời vào buổi: session-create/detail ─▶ session-invite (QR) ┄quét┄▶ session-join ─▶ session-detail
// Tuấn Kiệt (Ban chuyên môn) opens the QR invite of the seeded Saturday session; another club member opens the
// invite link (what the QR encodes — the camera scan itself needs a phone) and takes a slot.
import { launch, runner, api, apiLogin, demo, expect } from './lib.mjs';
let h = await launch('J10');
const r = runner(h, 'J10');
const { step, note } = r;
let session, code, before, joiner;
try {
  const kiet = await apiLogin(demo('tuan.kiet'));
  const from = new Date().toISOString().slice(0, 10), to = new Date(Date.now() + 14 * 864e5).toISOString().slice(0, 10);
  const mine = (await api('GET', `/me/sessions?from=${from}&to=${to}`, null, kiet.token)).json;
  const list = Array.isArray(mine) ? mine : mine.items;
  session = list.find((s) => /Thứ 7/.test(s.title) && s.status === 'open');
  expect(session, 'seeded Saturday session not found in /me/sessions: ' + list.map((s) => s.title).join(', '));
  before = (await api('GET', `/sessions/${session.id}/registrations`, null, kiet.token)).json;
  for (const name of ['hong.dao', 'thu.ha', 'anh.thu', 'bao.ngoc', 'hoang.nam']) {
    const u = await apiLogin(demo(name));
    if (!before.some((x) => x.user_id === u.user.id || x.user?.id === u.user.id)) { joiner = { name, ...u }; break; }
  }
  expect(joiner, 'every candidate is already registered');
  console.log('  session', session.title, session.id, '· registered', before.length, '· joiner', joiner.name);

  await step('Tuấn Kiệt: calendar → Saturday session detail', async () => {
    await h.login(demo('tuan.kiet'));
    await h.click(/^Lịch đấu$/, { settle: 3000 }); await h.shot('calendar');
    await h.go(`/sessions/${session.id}`); await h.waitText(/Giao lưu sáng Thứ 7/); await h.shot('session-detail');
  });
  await step('Mời bằng QR → session-invite (QR + 6-char code + link)', async () => {
    await h.scroll(300); await h.click(/^Mời bằng QR/, { settle: 3000 });
    await h.waitText(/^Mời vào buổi bằng QR$/); await h.shot('session-invite');
    const t = (await h.texts()).join(' | ');
    const m = t.match(/smashclub\.app\/s\/([A-Z0-9]{6})/);
    expect(m, 'invite link not shown: ' + t.slice(0, 500));
    code = m[1]; console.log('  invite code', code);
    expect(h.log.apiCalls.some((c) => c === `200 GET /sessions/${session.id}/invite`), 'invite not loaded from the API');
    await h.click(/^Hiển thị toàn màn hình$/, { settle: 2000 }); await h.shot('session-invite-fullscreen-qr');
  });
} catch (e) { /* recorded */ }
const firstLog = h.log; const shots = h.shots; await h.browser.close();

h = await launch('J10', shots);
const step2 = async (name, fn) => { try { await fn(); r.steps.push(['PASS', name]); console.log('PASS', name); } catch (e) { r.steps.push(['FAIL', name, e.message]); console.log('FAIL', name, e.message); await h.shot('FAIL-' + name.replace(/\W+/g, '_').slice(0, 40)); throw e; } };
try {
  expect(code, 'no invite code');
  r.steps.push(['N/V', 'scan the QR with the phone camera', 'NOT VERIFIABLE here (needs a device camera); the link encoded in the QR is opened instead']);
  await step2(`${joiner.name}: open the invite link /s/${code} → session-join preview`, async () => {
    await h.login(demo(joiner.name));
    await h.go(`/s/${code}`); await h.waitText(/^Giữ slot #\d+/); await h.shot('session-join');
    expect(await h.has(/Giao lưu sáng Thứ 7/), 'wrong session in the invite preview');
    expect(await h.has(/Đủ điều kiện/), 'joiner is not eligible');
    expect(await h.has(/Bích Phương · Ban chuyên môn mời bạn đăng ký/), 'inviter line does not show the real role');
    await h.scroll(700); await h.shot('session-join-cost');
  });
  await step2('Giữ slot → registered', async () => {
    await h.click(/^Giữ slot #\d+/, { settle: 3500 }); await h.shot('session-join-done');
    console.log('  visible:', (await h.texts()).join(' | ').slice(0, 800));
    expect(h.log.apiCalls.some((c) => new RegExp(`^20[01] POST /invites/${code}/accept$`).test(c)), 'invite accept not called / failed: ' + h.log.apiCalls.filter((c) => /invites/.test(c)).join(', '));
    const after = (await api('GET', `/sessions/${session.id}/registrations`, null, joiner.token)).json;
    const me = after.find((x) => x.user_id === joiner.user.id || x.user?.id === joiner.user.id);
    console.log('  registrations', before.length, '→', after.length, '· mine:', JSON.stringify(me).slice(0, 300));
    expect(me && me.status === 'registered', 'joiner has no registered slot');
  });
  await step2('→ session-detail shows my slot', async () => {
    const t = await h.texts();
    const cta = t.find((x) => /^(Xem buổi|Xem chi tiết buổi|Vào buổi|Xem chi tiết)/.test(x));
    if (cta) await h.click(new RegExp('^' + cta), { settle: 3500 }); else { note('nav', 'no CTA to the session on the success state; opening by URL. Visible: ' + t.join(' | ').slice(0, 300)); await h.go(`/sessions/${session.id}`); }
    await h.waitText(/^Chi tiết buổi giao lưu$/); await h.waitText(/Đã đăng ký \d+\//); await h.shot('session-detail-as-joiner');
    console.log('  visible:', (await h.texts()).join(' | ').slice(0, 900));
    expect(await h.has(new RegExp(`Đã đăng ký ${before.length + 1}/`)), 'roster count did not grow');
    expect(await h.has(/ Bạn [\d.]+ \d+$/), 'my slot tile is missing');
    expect(await h.has(/^Hủy vé$/), 'no "Hủy vé" action for my registration');
  });
} catch (e) { /* recorded */ }
console.log('--- J10 summary'); for (const s of r.steps) console.log(s.join(' · '));
console.log('--- api calls\n' + [...firstLog.apiCalls, '--- second browser', ...h.log.apiCalls].join('\n'));
console.log('--- api errors: ' + JSON.stringify([...firstLog.apiErrors, ...h.log.apiErrors]) + '\n--- console: ' + JSON.stringify([...firstLog.console, ...h.log.console]));
await h.browser.close();
process.exit(r.steps.some((s) => s[0] === 'FAIL') ? 1 : 0);
