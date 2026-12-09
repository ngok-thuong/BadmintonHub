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
await step('login', () => h.login(demo('tuan.kiet')));
await step('venue', async () => { await h.go('/venues/' + TP); await h.waitText(/Tân Phong/); });
await step('pick', async () => { await clickFree(/^Sân 3, (20|21):(00|30): Trống/); });
await step('hold', async () => { await h.click(/^Giữ chỗ$/, { pick: 'last', settle: 2000 }); await h.click(/Giữ chỗ 10 phút/, { settle: 3000 }); await h.waitText(/^Xác nhận$/); h.renumber(4); await h.shot('hold-countdown'); });
await step('cancel hold', async () => { await h.click(/^Huỷ giữ chỗ$/, { settle: 1500 }); h.renumber(5); await h.shot('hold-cancel-sheet-b'); await h.click(/^Huỷ đơn$/, { settle: 2500 }); });

console.log(res.join('\n')); console.log('api errors', JSON.stringify(h.log.apiErrors)); await h.browser.close();
