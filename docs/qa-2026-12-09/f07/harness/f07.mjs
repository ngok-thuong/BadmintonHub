import { launch, demo } from './lib.mjs';
const TP = '0193a000-0000-7000-8000-000000000001', TS = '0193a000-0000-7000-8000-000000000002', KH = '0193a000-0000-7000-8000-000000000004';
const CLUB = '01a23076-0e46-761e-8632-14c67051ba3e';
const h = await launch('f07');
const { page } = h;
const res = [];
async function step(name, fn) {
  try { await fn(); res.push('PASS ' + name); console.log('PASS', name); }
  catch (e) { res.push('FAIL ' + name + ' :: ' + e.message.slice(0, 300)); console.log('FAIL', name, e.message.slice(0, 600)); await h.shot('FAIL-' + name.replace(/\W+/g, '_').slice(0, 30)); }
}
await step('login', () => h.login(demo('tuan.kiet')));
await step('venue detail', async () => { await h.go('/venues/' + TP); await h.waitText(/Tân Phong/); await h.shot('venue-detail'); });
await step('grid', async () => {
  for (let i = 0; i < 8 && !(await h.hasAny(/^Sân 1, \d\d:\d\d/)); i++) await h.scroll(400);
  await h.scroll(150);
  await h.shot('availability-grid');
});
// Click the first free cell (evening) that is on screen; scroll the grid sideways until one is.
async function clickFree(re) {
  for (let k = 0; k < 12; k++) {
    const b = await page.evaluate((src) => {
      const re = new RegExp(src);
      for (const e of document.querySelectorAll('flt-semantics')) {
        const t = (e.getAttribute('aria-label') || e.textContent || '').trim();
        if (!re.test(t) || e.querySelector('flt-semantics')) continue;
        const r = e.getBoundingClientRect();
        if (r.width < 2) continue;
        return { x: r.x + r.width / 2, y: r.y + r.height / 2, t, top: r.top, bottom: r.bottom, left: r.left, right: r.right, H: innerHeight, W: innerWidth };
      }
      return null;
    }, re.source);
    if (!b) { await h.scroll(-200); continue; }
    if (b.top < 90) { await h.scroll(b.top - 200); continue; }
    if (b.bottom > b.H - 200) { await h.scroll(b.bottom - b.H + 260); continue; }
    if (b.left < 60 || b.right > b.W - 8) { await page.mouse.move(220, b.y); await page.mouse.wheel(b.left < 60 ? -200 : Math.min(400, b.right - b.W + 120), 0); await page.waitForTimeout(700); continue; }
    await page.mouse.click(b.x, b.y); await page.waitForTimeout(900); return b.t;
  }
  throw new Error('no free cell on screen for ' + re);
}
await step('pick slot', async () => {
  const t1 = await clickFree(/^Sân 2, (19|20):(00|30): Trống/);
  const [court, rest] = t1.split(', '); const hh = rest.slice(0, 5);
  const m = Number(hh.slice(0, 2)) * 60 + Number(hh.slice(3)) + 30;
  const next = `${court}, ${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}: Trống`;
  try { await clickFree(new RegExp('^' + next)); } catch (_) {}
  await h.shot('slot-selected');
});
await step('hold sheet', async () => { await h.click(/^Giữ chỗ$/, { pick: 'last', settle: 2000 }); await h.waitText(/Giữ chỗ 10 phút/); await h.shot('hold-sheet'); });
await step('hold', async () => { await h.click(/Giữ chỗ 10 phút/, { settle: 3000 }); await h.waitText(/^Xác nhận$/); await h.shot('hold-countdown'); });
await step('confirm', async () => { await h.click(/^Xác nhận$/, { pick: 'last', settle: 3000 }); await h.waitText(/Đã xác nhận/); await h.shot('booking-confirmed'); });
await step('my bookings', async () => { await h.go('/me/bookings'); await h.waitText(/Sắp tới/); await h.shot('my-bookings'); });
await step('reviews section', async () => {
  await h.go('/venues/' + TP); await h.waitText(/Tân Phong/);
  for (let i = 0; i < 14 && !(await h.has(/Xem tất cả/)); i++) await h.scroll(500);
  for (let i = 0; i < 6 && !(await h.has(/^(Viết đánh giá|Sửa đánh giá)$/)); i++) await h.scroll(-200);
  await h.shot('venue-reviews');
});
await step('review not eligible', async () => {
  await h.click(/^(Viết đánh giá|Sửa đánh giá)$/, { settle: 700 });
  await h.shot('review-checkin-only');
});
await step('all reviews', async () => { await h.go(`/venues/${TP}/reviews`); await h.waitText(/lượt|đánh giá/i); await h.shot('reviews-all'); });
await step('bookmark', async () => {
  await h.go('/venues/' + TP); await h.waitText(/Tân Phong/);
  if (await h.has(/^Lưu sân$/)) await h.click(/^Lưu sân$/, { settle: 1500 });
  console.log('bm calls', h.log.apiCalls.filter((c) => /bookmark/.test(c)));
  await h.go('/me/saved-venues'); await page.waitForTimeout(2500); if (!(await h.hasAny(/Tân Phong/))) throw new Error('saved list has no Tân Phong'); await h.shot('saved-venues');
});
await step('non-partner', async () => { await h.go('/venues/' + KH); await h.waitText(/Kỳ Hòa/); for (let i = 0; i < 6 && !(await h.has(/chưa nhận đặt/)); i++) await h.scroll(400); await h.shot('venue-non-partner'); });
await step('profile entries', async () => { await h.go('/me'); for (let i = 0; i < 8 && !(await h.has(/Sân đã lưu/)); i++) await h.scroll(400); await h.shot('profile-booking-entries'); });
const m = await launch('f07', h.shots);
{
  const h = m; const { page } = m;
  await step('login chairman', () => h.login(demo('minh.hoang')));
await step('court holds list', async () => { await h.go(`/clubs/${CLUB}/court-holds`); await h.waitText(/Giữ sân cố định/); await h.shot('court-holds-empty'); });
  await step('court hold create', async () => {
    await h.click(/^Giữ sân mới$/, { pick: 'last', settle: 2500 });
    await h.click(/Thần Sơn/, { settle: 2000 });
    await h.click(/^Sân 1$/, { settle: 600 });
    await h.click(/^T4$/, { settle: 600 });
    await h.shot('court-hold-form');
    await h.click(/^Giữ sân$/, { pick: 'last', settle: 3000 });
    await h.shot('court-hold-stepup');
    for (let i = 0; i < 20 && !h.log.debugCode; i++) await page.waitForTimeout(300);
    if (h.log.debugCode) { await h.type(String(h.log.debugCode)); await page.waitForTimeout(3500); }
    if (await h.hasAny(/Bỏ qua các tuần trùng/)) { await h.shot('court-hold-conflicts'); await h.click(/Bỏ qua các tuần trùng/, { settle: 3500 }); }
    await h.waitText(/Thần Sơn · Sân 1/, 20000);
    await h.shot('court-holds-list');
  });
  
  await step('write review', async () => {
    await h.go('/venues/' + TP); await h.waitText(/Tân Phong/);
    for (let i = 0; i < 14 && !(await h.has(/Xem tất cả/)); i++) await h.scroll(500);
    for (let i = 0; i < 6 && !(await h.has(/^(Viết đánh giá|Sửa đánh giá)$/)); i++) await h.scroll(-200);
    await h.click(/^(Viết đánh giá|Sửa đánh giá)$/, { settle: 1500 });
    if (!(await h.has(/Gửi đánh giá/))) { await h.shot('review-not-eligible'); throw new Error('sheet not opened (no check-in?)'); }
    await h.click(/^5 sao$/); await h.click(/^Thảm êm$/); await h.click(/^Đèn không chói$/);
    await h.shot('review-sheet');
    await h.click(/Gửi đánh giá/, { settle: 2500 });
    await h.shot('review-saved');
  });
  
  console.log('chair api errors', JSON.stringify(m.log.apiErrors));
  await m.browser.close();
}
console.log(res.join('\n'));
console.log('api errors', JSON.stringify(h.log.apiErrors));
console.log('console', JSON.stringify(h.log.console.slice(0, 10)));
await h.browser.close();
