// F02 avatar upload via F09 media at 390×844 (QA stack). Usage: node avatar.mjs
import { launch, demo } from './lib.mjs';
const h = await launch('f09', 24);
const { page } = h;
const res = [];
async function step(name, fn) {
  try { await fn(); res.push('PASS ' + name); } catch (e) { res.push('FAIL ' + name + ' :: ' + e.message.slice(0, 300)); await h.shot('FAIL-' + name.replace(/\W+/g, '_')); }
}
await step('login', () => h.login(demo('tuan.kiet')));
await step('edit', async () => { await h.go('/me/edit'); await page.waitForTimeout(3000); await h.shot('avatar-before'); });
await step('upload', async () => {
  const chooser = page.waitForEvent('filechooser', { timeout: 10000 });
  await page.mouse.click(229, 170); // camera badge (bottom-right of the 112 px avatar)
  await (await chooser).setFiles('/tmp/bhqa/photo.jpg');
  await page.waitForTimeout(1200); await h.shot('avatar-updated-toast');
  await page.waitForTimeout(6000); await h.shot('avatar-after');
});
await h.browser.close();
console.log(res.join('\n'));
console.log('console', JSON.stringify(h.log.console).slice(0, 800));
console.log('apiErrors', JSON.stringify(h.log.apiErrors));
