// Tour: every main mobile screen as Tuấn Kiệt, one screenshot each; records "sắp ra mắt", API errors (QA 01/12/2026).
import { launch, apiLogin, api, demo } from './lib.mjs';
const h = await launch('TOUR');
const me = await apiLogin(demo('tuan.kiet'));
const clubs = (await api('GET', '/me/clubs', null, me.token)).json;
const club0 = (clubs.items || clubs)[0]; const club = { ...club0, id: club0.club_id };
const venues = (await api('GET', '/venues', null, me.token)).json;
const venue = (venues.items || venues)[0];
const sess = (await api('GET', '/me/sessions', null, me.token)).json;
const s0 = (sess.items || sess)[0];
console.log('club', club?.id, club?.name, 'venue', venue?.id, 'session', s0?.id);
const results = [];
async function visit(name, path, extra) {
  const errBefore = h.log.apiErrors.length, conBefore = h.log.console.length;
  try {
    await h.go(path); await h.page.waitForTimeout(1500);
    if (extra) await extra();
    await h.shot(name);
    const t = (await h.allTexts()).join(' | ');
    const soon = (t.match(/[^|]{0,60}(sắp ra mắt|Sắp ra mắt)[^|]{0,80}/g) || []).slice(0, 3);
    const err = /Không tải được|Đã có lỗi|Lỗi|Chưa tải được/.test(t) ? (t.match(/[^|]{0,40}(Không tải được|Đã có lỗi|Chưa tải được)[^|]{0,60}/) || [''])[0] : '';
    results.push({ name, path, url: h.page.url().split('#')[1], apiErrors: h.log.apiErrors.slice(errBefore), console: h.log.console.slice(conBefore), soon, err });
  } catch (e) { results.push({ name, path, fail: e.message.slice(0, 300) }); }
}
await h.login(demo('tuan.kiet'));
await visit('home', '/home');
await visit('home-scrolled', '/home', () => h.scroll(700));
await visit('clubs-list', '/clubs');
await visit('club-overview', `/clubs/${club.id}`);
await visit('club-members', `/clubs/${club.id}/members`);
await visit('club-leaderboard', `/clubs/${club.id}/leaderboard`);
await visit('club-fund', `/clubs/${club.id}/fund`);
await visit('club-feed', `/clubs/${club.id}/feed`);
await visit('club-post-new', `/clubs/${club.id}/posts/new`);
await visit('club-invite', `/clubs/${club.id}/invite`);
await visit('club-audit', `/clubs/${club.id}/audit`);
await visit('club-upgrade-pro', `/clubs/${club.id}/upgrade`);
await visit('sessions-calendar', '/sessions');
if (s0) await visit('session-detail', `/sessions/${s0.id}`);
await visit('session-create', '/new/session');
await visit('session-create-scrolled', '/new/session', () => h.scroll(900));
await visit('explore-courts', '/explore');
await visit('explore-scrolled', '/explore', () => h.scroll(700));
if (venue) await visit('venue-detail', `/venues/${venue.id}`);
if (venue) await visit('venue-detail-scrolled', `/venues/${venue.id}`, () => h.scroll(900));
await visit('discover-clubs', '/discover/clubs');
await visit('search', '/search');
await visit('notifications', '/notifications');
await visit('me', '/me');
await visit('me-edit', '/me/edit');
await visit('me-settings', '/me/settings');
await visit('player-profile', `/players/${me.user.id}`);
await visit('new-club', '/new/club');
await visit('scan', '/scan');
console.log('RESULTS ' + JSON.stringify(results, null, 1));
console.log('ALL API ERRORS ' + JSON.stringify(h.log.apiErrors));
await h.browser.close();
