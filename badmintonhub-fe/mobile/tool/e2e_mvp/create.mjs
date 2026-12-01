// Create a session through the UI (/new/session) as Tuấn Kiệt: POST /clubs/{id}/sessions → invite QR screen.
import { launch, demo } from './lib.mjs';
const h = await launch('CREATE_SESSION');
await h.login(demo('tuan.kiet'));
await h.go('/new/session'); await h.page.waitForTimeout(2000);
await h.shot('form');
await h.tap(200, 465, 800); await h.type('QA buổi test 01/12');
await h.page.keyboard.press('Tab'); await h.page.waitForTimeout(500);
await h.shot('name-filled');
await h.click(/Tạo buổi giao lưu$/, { pick: 'last', settle: 4000 });
await h.shot('after-create');
console.log('URL', h.page.url());
console.log('TEXTS', (await h.texts()).slice(0, 30).join(' | '));
console.log('API', JSON.stringify(h.log.apiCalls.filter(c => /sessions|POST/.test(c))));
console.log('ERR', JSON.stringify(h.log.apiErrors), JSON.stringify(h.log.console));
await h.browser.close();
