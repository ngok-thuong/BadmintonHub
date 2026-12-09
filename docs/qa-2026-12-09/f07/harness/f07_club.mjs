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
h.renumber(Number(process.env.START || 0));
await h.browser.close();
const m = await launch('f07', Number(process.env.START || 0));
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
