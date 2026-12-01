// J5 Chi quỹ: wallet ─Tạo yêu cầu─▶ expense-create ─Gửi─▶ approvals ─Duyệt─▶ (step-up) ─▶ audit-detail
// Two people: Tuấn Kiệt (Ban chuyên môn) creates the request, Lan Ngọc (Thủ quỹ) approves it with an email step-up.
import { launch, runner, api, apiLogin, demo, expect } from './lib.mjs';
const TITLE = 'Nước suối buổi ' + new Date().toISOString().slice(11, 19);
let h = await launch('J5');
const r = runner(h, 'J5');
const { step, note } = r;
let clubId, code, expenseId, before;
try {
  const kiet = await apiLogin(demo('tuan.kiet'));
  clubId = (await api('GET', '/me/clubs', null, kiet.token)).json.primary_club_id;
  before = (await api('GET', `/clubs/${clubId}/fund`, null, kiet.token)).json;
  await step('Tuấn Kiệt: wallet', async () => {
    await h.login(demo('tuan.kiet'));
    await h.go(`/clubs/${clubId}/fund`); await h.waitText(/^Yêu cầu chi/); await h.shot('wallet');
  });
  await step('Tạo yêu cầu → expense-create, fill 100.000 ₫ · Nước · hoàn ứng', async () => {
    await h.click(/^Yêu cầu chi/, { settle: 2500 }); await h.waitText(/^Tạo yêu cầu chi$/);
    await h.click(/^\+100k$/); await h.click(/^Nước$/);
    await h.fillAt(190, 575, TITLE); await h.fillAt(190, 675, 'E2E J5 walk-through');
    await h.shot('expense-create');
    await h.scroll(900); await h.click(/^Hoàn ứng cho tôi$/); await h.shot('expense-create-payee-flow');
    expect(await h.has(/^Gửi · 100\.000 ₫$/), 'submit button does not show the amount');
  });
  await step('Gửi → "Đã gửi #EXP-…" with the approval flow', async () => {
    await h.click(/^Gửi · 100\.000/, { settle: 3000 });
    await h.waitText(/^Đã gửi #EXP-\d+$/); await h.shot('expense-sent');
    code = (await h.texts()).find((t) => /^Đã gửi #EXP-/.test(t)).replace('Đã gửi #', '');
    expect(h.log.apiCalls.some((c) => /^201 POST \/funds\/.*\/expense-requests$/.test(c)), 'expense request was not POSTed');
    expect(await h.has(/Lan Ngọc Thủ quỹ Đang chờ/), 'treasurer not in the approval flow');
    console.log('  created', code);
  });
  await step('→ approvals centre (requester sees it pending, cannot self-approve)', async () => {
    await h.click(/^Xem trung tâm phê duyệt$/, { settle: 3000 }); await h.shot('approvals-as-requester');
    expect(/\/fund\/approvals/.test(h.page.url()), 'not on approvals: ' + h.page.url());
    expect(await h.hasAny(new RegExp(code)) || await h.has(new RegExp(code)), code + ' not listed');
  });
} catch (e) { /* recorded */ }
const firstLog = h.log; const shots = h.shots; await h.browser.close();

h = await launch('J5', shots); r.h = h;
const step2 = async (name, fn) => { try { await fn(); r.steps.push(['PASS', name]); console.log('PASS', name); } catch (e) { r.steps.push(['FAIL', name, e.message]); console.log('FAIL', name, e.message); await h.shot('FAIL-' + name.replace(/\W+/g, '_').slice(0, 40)); throw e; } };
try {
  expect(code, 'no expense was created');
  const ngoc = await apiLogin(demo('lan.ngoc'));
  await step2('Lan Ngọc (Thủ quỹ): approvals centre shows the request', async () => {
    await h.login(demo('lan.ngoc'));
    await h.go(`/clubs/${clubId}/fund/approvals`); await h.waitText(/^Duyệt$/);
    await h.page.waitForTimeout(1500); await h.shot('approvals-as-treasurer');
    expect(await h.hasAny(new RegExp(code)), code + ' is not the focused request: ' + (await h.allTexts()).join(' | ').slice(0, 600));
  });
  await step2('Duyệt → server demands step-up → email code sheet', async () => {
    await h.click(/^Duyệt$/, { settle: 2500 });
    await h.waitText(/^Xác thực lại$/); await h.shot('step-up-sheet');
    expect(h.log.apiCalls.some((c) => /^403 POST \/expense-requests\/.*\/approve$/.test(c)), 'approve was not challenged with 403 step-up');
    expect(h.log.apiCalls.some((c) => /^201 POST \/me\/step-up$/.test(c)), 'step-up challenge not requested');
    expenseId = h.log.apiCalls.find((c) => /\/approve$/.test(c)).split('/')[2];
  });
  await step2('enter the emailed code → approved', async () => {
    // The code field is a transparent TextField (Opacity 0 → no semantics node), which Flutter web cannot type into
    // while accessibility mode is on (the harness needs it). The dev-only "Mã demo" chip submits the same code
    // (debug_code from POST /me/step-up) through the same verify call.
    await h.click(/^Mã demo: \d{6}$/, { settle: 500 });
    await h.page.waitForTimeout(3500); await h.shot('approved');
    console.log('  visible:', (await h.texts()).join(' | ').slice(0, 900));
    expect(h.log.apiCalls.some((c) => /^200 POST \/expense-requests\/.*\/approve$/.test(c)), 'approve did not succeed after step-up: ' + h.log.apiCalls.filter((c) => /approve|step-up/.test(c)).join(', '));
    const e = (await api('GET', `/expense-requests/${expenseId}`, null, ngoc.token)).json;
    console.log('  expense:', e.code, e.status);
    expect(e.status === 'approved', 'expense status ' + e.status);
    const f = (await api('GET', `/clubs/${clubId}/fund`, null, ngoc.token)).json;
    console.log('  fund held', before.held, '→', f.held, '· available', before.available, '→', f.available);
    expect(f.held === before.held + 100000, 'approved expense did not hold 100.000 (held ' + f.held + ')');
  });
  await step2('→ audit detail of the approval (hash-chained record)', async () => {
    await h.click(/^Xem bản ghi$/, { settle: 3500 });
    await h.waitText(/^Nhật ký bảo mật$/); await h.shot('security-log');
    // T-4 shows the Vietnamese status ("Đã duyệt"); older builds printed the raw `approved`.
    const row = /#AUD-\d+.*Lan Ngọc.*(approved|Đã duyệt|duyệt chi)/;
    expect(await h.has(row), 'approval is not in the security log: ' + (await h.texts()).join(' | ').slice(0, 600));
    await h.click(row, { settle: 3500 }); await h.shot('audit-detail');
    const t = (await h.texts()).join(' | ');
    console.log('  visible:', t.slice(0, 1500));
    expect(h.log.apiCalls.some((c) => /^200 GET \/clubs\/.*\/audit-logs\/[0-9a-f-]{36}/.test(c)) || /hash/i.test(t), 'audit detail did not load');
    await h.scroll(900); await h.shot('audit-detail-chain');
  });
} catch (e) { /* recorded */ }
h.log.apiCalls = [...firstLog.apiCalls, '--- second browser (Lan Ngọc)', ...h.log.apiCalls];
h.log.apiErrors = [...firstLog.apiErrors, ...h.log.apiErrors]; h.log.console = [...firstLog.console, ...h.log.console];
console.log('--- visible: ' + (await h.texts()).join(' | ').slice(0, 1500));
console.log('--- J5 summary'); for (const s of r.steps) console.log(s.join(' · '));
console.log('--- api calls\n' + h.log.apiCalls.join('\n'));
console.log('--- api errors: ' + JSON.stringify(h.log.apiErrors) + '\n--- console: ' + JSON.stringify(h.log.console));
await h.browser.close();
process.exit(r.steps.some((s) => s[0] === 'FAIL') ? 1 : 0);
