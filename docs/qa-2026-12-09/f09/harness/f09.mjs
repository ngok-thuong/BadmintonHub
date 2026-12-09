// F09 walk-through at 390×844 on the QA stack (bh_qa, API :8130, web :8194). Usage: CLUB=<smashers q7 id> node f09.mjs
import { launch, demo } from './lib.mjs';
const CLUB = process.env.CLUB;
const h = await launch('f09');
const { page } = h;
const res = [];
const dump = async (x, tag) => console.log('--', tag, (await x.allTexts()).slice(0, 70).join(' | ').slice(0, 2500));
async function waitAny(x, re, ms = 15000) {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) { if (await x.hasAny(re)) return; await x.page.waitForTimeout(300); }
  throw new Error('timeout waiting for ' + re);
}
// Click the node whose label matches, preferring the one lowest on screen when pick='last'.
async function tapLabel(x, re, { pick = 'first', minY = 70, maxY = 770, settle = 900, long = false } = {}) {
  const b = await x.page.evaluate(({ src, flags, pick, minY, maxY }) => {
    const re = new RegExp(src, flags); const hits = [];
    for (const e of document.querySelectorAll('flt-semantics')) {
      const t = (e.getAttribute('aria-label') || e.textContent || '').trim().replace(/\s+/g, ' ');
      if (!re.test(t)) continue;
      const r = e.getBoundingClientRect();
      if (r.width < 2 || r.top < minY || r.bottom > maxY) continue;
      hits.push({ x: r.x + r.width / 2, y: r.y + r.height / 2, a: r.width * r.height });
    }
    if (!hits.length) return null;
    hits.sort((p, q) => (pick === 'last' ? q.y - p.y : pick === 'small' ? p.a - q.a : p.y - q.y));
    return hits[0];
  }, { src: re.source, flags: re.flags, pick, minY, maxY });
  if (!b) throw new Error('nothing on screen matches ' + re);
  if (long) { await x.page.mouse.move(b.x, b.y); await x.page.mouse.down(); await x.page.waitForTimeout(900); await x.page.mouse.up(); }
  else await x.page.mouse.click(b.x, b.y);
  await x.page.waitForTimeout(settle);
}
async function step(name, fn, x = h) {
  try { await fn(); res.push('PASS ' + name); console.log('PASS', name); }
  catch (e) { res.push('FAIL ' + name + ' :: ' + e.message.slice(0, 300)); console.log('FAIL', name, e.message.slice(0, 400)); await dump(x, 'fail'); await x.shot('FAIL-' + name.replace(/\W+/g, '_').slice(0, 30)); }
}
await step('login', () => h.login(demo('tuan.kiet')));
await step('feed', async () => { await h.go('/clubs/' + CLUB + '/feed'); await waitAny(h, /Bài ghim/); await page.waitForTimeout(1500); await h.shot('feed-pinned'); });
await step('feed posts', async () => { await h.scroll(560); await h.shot('feed-video-post'); await h.scroll(700); await h.shot('feed-find-qa'); await h.scroll(700); await h.shot('feed-end'); });
await step('filter qa', async () => {
  await h.scroll(-4000);
  await page.mouse.move(250, 417); await page.mouse.wheel(400, 0); await page.waitForTimeout(700);
  await tapLabel(h, /^Hỏi đáp$/); await page.waitForTimeout(1500); await h.shot('filter-qa');
  await page.mouse.move(250, 417); await page.mouse.wheel(-600, 0); await page.waitForTimeout(700);
  await tapLabel(h, /^Tất cả$/); await page.waitForTimeout(1500);
});
await step('reaction picker', async () => {
  await h.scroll(-4000); await h.scroll(560);
  await tapLabel(h, /Thích$/, { pick: 'last', long: true, settle: 900 }); await h.shot('reaction-picker');
  await page.mouse.click(195, 600); await page.waitForTimeout(600);
});
await step('post detail', async () => {
  await h.go('/clubs/' + CLUB + '/feed'); await waitAny(h, /Bài ghim/); await page.waitForTimeout(1200);
  await h.scroll(-4000); await h.scroll(560); await page.mouse.click(195, 290); await page.waitForTimeout(2500);
  // go_router push does not update the hash URL on web; the screenshot is the check.
  await page.waitForTimeout(1500); await h.shot('post-detail'); await dump(h, 'detail');
});
await step('comments', async () => { await h.scroll(650); await h.shot('post-comments'); await h.scroll(650); await h.shot('post-comments-more'); await dump(h, 'comments'); });
await step('reaction chip', async () => {
  await h.scroll(-4000); await page.mouse.click(152, 750); await page.waitForTimeout(1800); await h.shot('reaction-fire');
});
await step('write comment', async () => {
  await page.mouse.click(185, 812); await page.waitForTimeout(700);
  await h.type('Tối nay tái đấu nhé, lần này em giữ lưới 🏸');
  await h.shot('comment-typing');
  await page.mouse.click(355, 812); await page.waitForTimeout(2500);
  await h.shot('comment-sent');
});
await step('reply', async () => {
  await h.scroll(600);
  await tapLabel(h, /^Trả lời$/, { settle: 900 });
  await h.shot('reply-to'); await dump(h, 'reply');
  await h.type('Chuẩn luôn!');
  await page.mouse.click(355, 812); await page.waitForTimeout(2500);
  await h.shot('reply-sent');
});
await step('report sheet', async () => {
  await h.scroll(-4000);
  await page.mouse.click(360, 31); await page.waitForTimeout(1000);
  await h.shot('post-menu'); await dump(h, 'menu');
  await tapLabel(h, /^Báo cáo/, { pick: 'last', maxY: 844, settle: 1000 }); await h.shot('report-sheet');
  await tapLabel(h, /^Spam/, { maxY: 844, settle: 600 });
  await tapLabel(h, /^Gửi báo cáo$/, { pick: 'last', maxY: 844, settle: 2500 }); await h.shot('report-sent'); await dump(h, 'reported');
});
await step('composer', async () => { await h.go('/clubs/' + CLUB + '/posts/new'); await page.waitForTimeout(2500); await h.shot('composer'); });
await step('composer photo', async () => {
  const chooser = page.waitForEvent('filechooser', { timeout: 10000 });
  await tapLabel(h, /^Chọn ảnh$/, { pick: 'small', settle: 400 });
  await (await chooser).setFiles('/tmp/bhqa/photo.jpg');
  await page.waitForTimeout(5000);
  await h.fillAt(195, 330, 'Ảnh sân 3 tối qua, ánh đèn mới đẹp hẳn 💡');
  await page.waitForTimeout(1000);
  await h.shot('composer-photo'); await dump(h, 'composer-photo');
});
await step('publish', async () => {
  await tapLabel(h, /^Đăng$/, { pick: 'last', maxY: 844, settle: 4000 });
  await page.waitForTimeout(2500); await h.shot('feed-after-post');
  await h.scroll(400); await h.shot('feed-new-photo-post'); await dump(h, 'after-post');
});
const hl = h.log; await h.browser.close();
// Chairman: report queue + moderation menu
const c = await launch('f09', h.shots);
await step('chairman login', () => c.login(demo('minh.hoang')), c);
await step('report queue', async () => { await c.go('/clubs/' + CLUB + '/reports'); await c.page.waitForTimeout(3000); await c.shot('report-queue'); await dump(c, 'queue'); }, c);
await step('chairman menu', async () => {
  await c.go('/clubs/' + CLUB + '/feed'); await waitAny(c, /Bài ghim/); await c.scroll(560);
  await tapLabel(c, /^Thêm$/, { minY: 150, maxY: 700, settle: 1000 }); await c.shot('chairman-post-menu'); await dump(c, 'cmenu');
}, c);
await step('hide sheet', async () => {
  await tapLabel(c, /^Ẩn bài/, { settle: 1000 }); await c.shot('hide-sheet'); await dump(c, 'hide');
}, c);
await c.browser.close();
console.log(res.join('\n'));
console.log('console', JSON.stringify([...hl.console, ...c.log.console]).slice(0, 1500));
console.log('apiErrors', JSON.stringify([...hl.apiErrors, ...c.log.apiErrors]));
