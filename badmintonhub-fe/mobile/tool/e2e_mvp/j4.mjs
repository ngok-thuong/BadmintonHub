// J4 Nạp quỹ: home(pill)/wallet ─Nạp─▶ topup ─đã nhận tiền─▶ (confetti) ─▶ wallet
// The bank is played by app/scripts/demo_bank_webhook.py (signed "tiền về" notice for the seeded Smashers Q7 fund).
import { execFileSync } from 'node:child_process';
import { launch, runner, api, apiLogin, demo, expect, API } from './lib.mjs';
const h = await launch('J4');
const { step, note, finish } = runner(h, 'J4');
const AMOUNT = 150000;
let intent, before, clubId;
h.page.on('response', (r) => { if (/\/payment-intents$/.test(r.url()) && r.request().method() === 'POST') r.json().then((j) => { intent = j; }).catch(() => {}); });
const money = (n) => n.toLocaleString('vi-VN');
try {
  const kiet = await apiLogin(demo('tuan.kiet'));
  await step('login → home fund pill shows the real fund balance', async () => {
    clubId = (await api('GET', '/me/clubs', null, kiet.token)).json.primary_club_id;
    before = (await api('GET', `/clubs/${clubId}/fund`, null, kiet.token)).json;
    await h.login(demo('tuan.kiet'));
    await h.waitText(/^Nạp$/); await h.page.waitForTimeout(1500); await h.shot('home-fund-pill');
    expect(h.log.apiCalls.some((c) => c === `200 GET /clubs/${clubId}/fund`), 'home did not load the fund of my club');
    console.log('  fund before:', before.balance, 'available', before.available, 'held', before.held);
  });
  await step('Nạp → top-up screen (suggested 150.000 Quỹ tháng)', async () => {
    await h.click(/^Nạp$/, { settle: 2500 });
    await h.waitText(/^Tạo mã QR · 150\.000/); await h.shot('topup');
  });
  await step('Tạo mã QR → VietQR + transfer content', async () => {
    await h.click(/^Tạo mã QR · 150\.000/, { settle: 3000 });
    expect(intent && intent.id, 'no payment intent created');
    console.log('  intent:', JSON.stringify(intent).slice(0, 500));
    await h.shot('topup-qr'); console.log('  visible:', (await h.texts()).join(' | ').slice(0, 900));
    const content = intent.transfer_content ?? intent.content ?? intent.memo;
    expect(content, 'intent has no transfer content field: ' + Object.keys(intent));
    intent._content = content;
    await h.scroll(500); await h.page.waitForTimeout(600); await h.shot('topup-qr-details');
    const all = (await h.allTexts()).join(' | ');
    if (!all.includes(content)) { console.log('  all labels:', all.slice(0, 1200)); throw new Error('transfer content ' + content + ' not shown on screen'); }
  });
  await step('bank reports the transfer (signed webhook) → app shows "đã nhận tiền" in realtime', async () => {
    const out = execFileSync('./be.sh', ['uv', 'run', 'python', '-m', 'app.scripts.demo_bank_webhook', intent._content, String(AMOUNT), '--api', API.replace(/\/api\/v1$/, '')], { encoding: 'utf8' });
    console.log('  webhook:', out.trim().slice(0, 300));
    expect(/^20\d/.test(out.trim()), 'webhook rejected: ' + out);
    await h.page.waitForTimeout(1200); await h.shot('topup-received-confetti');
    await h.waitText(/[Đđ]ã nhận|thành công|Đã ghi/i, 12000);
    await h.page.waitForTimeout(1500); await h.shot('topup-received');
    console.log('  visible:', (await h.texts()).join(' | ').slice(0, 700));
  });
  await step('→ wallet: balance +150.000 and a ledger row', async () => {
    const after = (await api('GET', `/clubs/${clubId}/fund`, null, kiet.token)).json;
    console.log('  fund after:', after.balance);
    expect(after.balance === before.balance + AMOUNT, `balance ${before.balance} → ${after.balance}, expected +${AMOUNT}`);
    await h.click(/^Về Quỹ CLB$/, { settle: 3500 }); await h.shot('wallet');
    expect(/\/fund$/.test(h.page.url()), 'not on wallet: ' + h.page.url());
    // The hero balance is painted but not exposed as a semantics label; the screenshot + the API are the evidence.
    if (!(await h.hasAny(new RegExp(money(after.balance).replace(/\./g, '\\.'))))) note('a11y', 'wallet hero balance ' + money(after.balance) + ' ₫ is not in the semantics tree (visible in screenshot)');
    await h.scroll(1200); await h.shot('wallet-breakdown');
    await h.scroll(1500); await h.shot('wallet-ledger');
    expect((await h.texts()).some((t) => t.includes(intent._content) && /\+150\.000/.test(t)), 'ledger row for ' + intent._content + ' not visible');
    console.log('  visible:', (await h.texts()).join(' | ').slice(0, 900));
  });
} catch (e) { /* recorded */ }
await finish();
