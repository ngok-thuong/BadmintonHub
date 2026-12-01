// Q-3 / P0-6 regression: each club-scoped screen for each club of one user (one role per club), recording 4xx.
// Usage: node roles.mjs <demo user> [tag]  e.g. `node roles.mjs tuan.kiet` (BCM · Chủ nhiệm · Thành viên), `lan.ngoc` (Thủ quỹ).
// Exit 1 when any screen got a 403 (a role was offered something it cannot do).
import { launch, apiLogin, api, demo } from './lib.mjs';
const who = process.argv[2] || 'tuan.kiet';
const tag = process.argv[3] || 'run';
const me = await apiLogin(demo(who));
const list = ((j) => j.items || j)((await api('GET', '/me/clubs', null, me.token)).json);
const h = await launch(`ROLES-${tag}-${who}`);
await h.login(demo(who));
const res = [];
async function visit(name, path, extra) {
  const e0 = h.log.apiErrors.length;
  try {
    await h.go(path); await h.page.waitForTimeout(1800);
    if (extra) await extra();
    await h.shot(name);
    res.push({ name, err: h.log.apiErrors.slice(e0) });
  } catch (e) { res.push({ name, fail: e.message.slice(0, 200) }); }
}
await visit('home', '/home');
await visit('sessions', '/sessions');
await visit('new-session', '/new/session');
await visit('profile', '/me');
for (const c of list) {
  const id = c.club_id || c.id;
  const k = `${(c.name || '').normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/\W+/g, '_').slice(0, 14)}-${c.role}`;
  await visit(`${k}-overview`, `/clubs/${id}`);
  await visit(`${k}-overview2`, `/clubs/${id}`, () => h.scroll(800));
  await visit(`${k}-members`, `/clubs/${id}/members`);
  await visit(`${k}-fund`, `/clubs/${id}/fund`);
  await visit(`${k}-invite`, `/clubs/${id}/invite`);
  await visit(`${k}-audit`, `/clubs/${id}/audit`);
  await visit(`${k}-leaderboard`, `/clubs/${id}/leaderboard`);
}
for (const r of res) console.log(JSON.stringify(r));
const forbidden = h.log.apiErrors.filter((e) => e.startsWith('403 '));
console.log('ALL 4XX ' + JSON.stringify(h.log.apiErrors));
console.log(forbidden.length ? `FAIL ${forbidden.length} × 403` : 'PASS no 403');
await h.browser.close();
process.exit(forbidden.length ? 1 : 0);
