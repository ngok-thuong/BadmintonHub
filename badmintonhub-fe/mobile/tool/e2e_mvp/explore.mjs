// Ad-hoc exploration: node explore.mjs <path> [click-regex ...]  — prints visible semantics after each click and saves shots.
import { launch } from './lib.mjs';
const [path, ...clicks] = process.argv.slice(2);
const h = await launch('explore');
await h.open(path);
await h.page.waitForTimeout(2500);
console.log((await h.texts()).join(' | '));
await h.shot('start');
for (const c of clicks) {
  await h.click(new RegExp(c));
  await h.page.waitForTimeout(1200);
  console.log('--- after', c, '\n' + (await h.texts()).join(' | '));
  await h.shot('after');
}
console.log(h.log);
await h.browser.close();
