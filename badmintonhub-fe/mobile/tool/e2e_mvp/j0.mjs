// J0 Khởi động: splash → register → otp → register/password → onboarding-profile → onboarding-club → home
import { launch } from './lib.mjs';
const h = await launch('J0');
const email = `e2e.j0.${Date.now()}@example.com`;
const steps = [];
const step = async (name, fn) => {
  try { await fn(); steps.push(['PASS', name]); console.log('PASS', name); }
  catch (e) { steps.push(['FAIL', name, e.message]); console.log('FAIL', name, e.message); await h.shot('FAIL-' + name.replace(/\W+/g, '_')); throw e; }
};
try {
  await h.open('/');
  await h.page.waitForTimeout(2500);
  await step('splash', async () => { await h.waitText(/^Tạo tài khoản$/); await h.shot('splash'); });
  await step('register screen', async () => { await h.click(/^Tạo tài khoản$/); await h.waitText(/^EMAIL$/); await h.shot('register'); });
  await step('submit email + consent', async () => {
    await h.tap(200, 535); await h.type(email);
    await h.tap(36, 616);
    await h.shot('register-filled');
    const btns = await h.texts(); console.log(btns.join(' | '));
    await h.click(/^Tạo tài khoản$/, { settle: 2500, pick: 'last' });
    await h.waitText(/Xác nhận email|Nhập mã/);
    await h.shot('otp');
  });
} catch (e) { /* reported above */ }
console.log((await h.texts()).join(' | '));
console.log(JSON.stringify(h.log, null, 1));
await h.browser.close();
