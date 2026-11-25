import { launch } from './lib.mjs';
const h = await launch('00-smoke');
await h.open('/');
await h.page.waitForTimeout(3000);
console.log(await h.texts());
await h.shot('splash');
console.log(h.log);
await h.browser.close();
