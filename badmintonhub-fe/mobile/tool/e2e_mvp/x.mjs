// Ad-hoc driver: node x.mjs <email|-> <action>...   actions: go:/path  click:regex  last:regex  tap:x,y  type:text  fill:x,y=text
// shot:name  wait:ms  scroll:dy  texts  boxes:regex   (screenshots land in e2e-artifacts/explore/)
import { launch } from './lib.mjs';
const [who, ...acts] = process.argv.slice(2);
const h = await launch('explore');
try {
  if (who !== '-') await h.login(who.includes('@') ? who : who + '@demo.smashclub.app'); else { await h.open('/'); await h.page.waitForTimeout(2000); }
  for (const a of acts) {
    const i = a.indexOf(':'); const k = i < 0 ? a : a.slice(0, i); const v = i < 0 ? '' : a.slice(i + 1);
    if (k === 'go') await h.go(v);
    else if (k === 'click') await h.click(new RegExp(v), { settle: 2000 });
    else if (k === 'last') await h.click(new RegExp(v), { settle: 2000, pick: 'last' });
    else if (k === 'tap') { const [x, y] = v.split(',').map(Number); await h.tap(x, y, 1500); }
    else if (k === 'type') await h.type(v);
    else if (k === 'fill') { const j = v.indexOf('='); const [x, y] = v.slice(0, j).split(',').map(Number); await h.fillAt(x, y, v.slice(j + 1)); }
    else if (k === 'shot') await h.shot(v);
    else if (k === 'wait') await h.page.waitForTimeout(Number(v));
    else if (k === 'scroll') await h.scroll(Number(v));
    else if (k === 'texts') console.log('TEXTS[' + h.page.url().replace(/^https?:\/\/[^/]+/, '') + '] ' + (await h.texts()).join(' | '));
    else if (k === 'boxes') {
      for (const e of await h.page.locator('flt-semantics').all()) {
        const t = ((await e.getAttribute('aria-label')) || (await e.textContent()) || '').trim().replace(/\s+/g, ' ');
        if (new RegExp(v).test(t)) console.log('BOX', JSON.stringify(t.slice(0, 60)), JSON.stringify(await e.boundingBox()));
      }
    }
  }
} catch (e) { console.log('ERR', e.message); await h.shot('ERR'); }
console.log('API\n' + h.log.apiCalls.join('\n')); console.log('CONSOLE', JSON.stringify(h.log.console));
await h.browser.close();
