// J0 Khởi động: splash → register → otp → register/password → onboarding-profile → onboarding-club → home
import { launch, runner } from './lib.mjs';
const h = await launch('J0');
const email = `e2e.j0.${Date.now()}@example.com`;
const { step, finish } = runner(h, 'J0');
try {
  await h.open('/');
  await h.page.waitForTimeout(2500);
  await step('splash', async () => { await h.waitText(/^Tạo tài khoản$/); await h.shot('splash'); });
  await step('register screen', async () => { await h.click(/^Tạo tài khoản$/); await h.waitText(/^EMAIL$/); await h.shot('register'); });
  await step('submit email + consent', async () => {
    await h.page.waitForTimeout(1500); await h.tap(200, 535, 1000); await h.type(email); await h.page.waitForTimeout(600);
    await h.tap(36, 616);
    await h.shot('register-filled');
    await h.click(/^Tạo tài khoản$/, { settle: 2500, pick: 'last' });
    await h.waitText(/Xác nhận email|Nhập mã/);
    await h.shot('otp');
  });
  await step('otp (auto-submits on 6th digit)', async () => {
    await h.page.keyboard.type(h.log.debugCode, { delay: 120 });
    await h.waitText(/Tạo mật khẩu Lần sau/, 15000);
    await h.shot('set-password');
  });
  await step('set password', async () => {
    await h.tap(190, 290, 800); await h.type('SmashClub@2026');
    await h.tap(190, 415, 800); await h.type('SmashClub@2026');
    await h.shot('password-filled');
    await h.click(/^Lưu mật khẩu$/, { settle: 3000 });
    await h.shot('after-password');
  });
  await step('onboarding profile', async () => {
    await h.tap(190, 247, 800); await h.type('Tester J0');
    await h.page.keyboard.press('Enter'); await h.page.waitForTimeout(500);
    await h.click(/^1\.200 Phong trào/); await h.shot('profile-filled');
    await h.click(/^Tiếp tục$/, { settle: 2500 }); await h.shot('after-profile');
  });
  // Step 3 by invite code (the 6-box field at the top of the hero card); j0s.mjs covers the no-code suggestion path.
  await step('onboarding club: enter invite code', async () => {
    await h.tap(58, 328, 900); await h.type('TDCLUB'); await h.page.waitForTimeout(2500); await h.shot('club-code-entered');
    if (!(await h.has(/Tham gia ngay/))) await h.click(/^Xác nhận$/, { settle: 3000 });
    await h.shot('club-from-onboarding');
  });
  await step('join club', async () => {
    await h.click(/Tham gia ngay/, { settle: 3000 }); await h.shot('after-join');
  });
  await step('enter club', async () => {
    await h.click(/^Vào CLB$/, { settle: 3000 }); await h.waitText(/Badminton Thủ Đức Club/); await h.shot('club-detail');
  });
  await step('home', async () => {
    await h.click(/^Trang chủ/, { settle: 3000 }); await h.shot('home');
    if (!/\/home$/.test(h.page.url())) throw new Error('not on /home: ' + h.page.url());
  });
} catch (e) { /* recorded */ }
console.log('  account:', email);
await finish();
