// J0s (P0-5): a new player WITHOUT an invite code: register → onboarding → step 3 suggestion (GET /clubs/suggestions)
// → /discover/clubs/:id → join (open club) or request (approval) → Tìm CLB lists GET /clubs/search results.
import { launch, runner } from './lib.mjs';
const h = await launch('J0s');
const email = `e2e.j0s.${Date.now()}@example.com`;
const { step, finish } = runner(h, 'J0s');
let club = '';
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
  await step('onboarding club: suggestions from the API', async () => {
    await h.waitText(/^Xem$/, 15000); await h.shot('suggestions');
    if (!h.log.apiCalls.some((c) => /^200 GET \/clubs\/suggestions/.test(c))) throw new Error('no GET /clubs/suggestions 200');
    await h.click(/^Xem$/, { settle: 3000 });
    // context.push does not rewrite the URL: check the page and its public-card call instead.
    await h.waitText(/^(Tham gia ngay|Gửi yêu cầu tham gia)$/, 15000);
    if (!h.log.apiCalls.some((c) => /^200 GET \/clubs\/[0-9a-f-]{36}\/public$/.test(c))) throw new Error('no GET /clubs/{id}/public 200');
    if (h.log.apiCalls.some((c) => /\/invites\//.test(c))) throw new Error('an invite endpoint was called without a code');
    club = (await h.texts()).find((t) => /CLB|Club|Cầu Lông|Kèo|Smash/.test(t) && !/Lời mời|^TÌM CLB$/i.test(t)) || '';
    await h.shot('club-by-id');
  });
  await step('join without a code', async () => {
    if (await h.has(/^Tham gia ngay$/)) {
      await h.click(/^Tham gia ngay$/, { settle: 3500 }); await h.waitText(/Bạn đã là thành viên/);
    } else {
      await h.tap(195, 560, 800); await h.type('Em mới chơi, xin vào CLB ạ');
      await h.click(/^Gửi yêu cầu tham gia$/, { pick: 'last', settle: 3500 }); await h.waitText(/Đã gửi yêu cầu|Đang chờ duyệt/);
    }
    if (!h.log.apiCalls.some((c) => /^201 POST \/clubs\/[0-9a-f-]+\/join-requests/.test(c))) throw new Error('no POST /clubs/{id}/join-requests 201');
    await h.shot('after-join');
  });
  await step('Tìm CLB lists real clubs', async () => {
    await h.go('/discover/clubs'); await h.page.waitForTimeout(2500);
    if (await h.hasAny(/sắp ra mắt/)) throw new Error('discover still says "sắp ra mắt"');
    await h.waitText(/Độ khớp \d+%/); await h.shot('discover');
    if (!h.log.apiCalls.some((c) => /^200 GET \/clubs\/search/.test(c))) throw new Error('no GET /clubs/search 200');
  });
} catch (e) { /* recorded */ }
console.log('  account:', email, '· club:', club);
await finish();
