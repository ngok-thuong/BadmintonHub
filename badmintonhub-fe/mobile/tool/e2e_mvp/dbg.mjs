import { launch } from './lib.mjs';
const h = await launch('explore');
await h.open('/register');
await h.tap(200, 535); await h.type('a.b@example.com'); await h.tap(36, 616);
await h.click(/^Tạo tài khoản$/, { pick: 'last', settle: 2500 });
const els = await h.page.locator('flt-semantics').all();
for (const e of els) {
  const t = ((await e.textContent()) || '').trim();
  if (/^[0-9] /.test(t) || /Xoá/.test(t)) console.log(JSON.stringify(t), JSON.stringify(await e.boundingBox()));
}
await h.shot('keypad');
await h.browser.close();
