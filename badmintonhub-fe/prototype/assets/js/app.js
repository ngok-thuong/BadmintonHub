/* SmashClub prototype runtime.
 * Declarative hooks (see badmintonhub-fe/prototype/README.md):
 *   <header data-app-header data-title data-kicker data-back data-actions="search,bell,avatar,more,share,close" [data-dark]>
 *   <nav data-app-nav data-active="home|sessions|explore|club|profile">
 *   <div data-club-tabs data-active="overview|feed|fund|ranking|members">
 *   data-href · data-success · data-confetti · data-toast · data-sheet-open · data-sheet-close
 *   data-count · data-progress · data-tilt · .seg[data-seg-for] · [data-chip-group]
 */
(() => {
  'use strict';
  const ROOT = new URL('../../', document.currentScript.src); // → prototype/
  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const PLATFORM = document.documentElement.dataset.platform || 'ios'; // set by theme.js boot
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const store = {
    get(k) { try { return sessionStorage.getItem(k); } catch (e) { return null; } },
    set(k, v) { try { sessionStorage.setItem(k, v); } catch (e) {} },
  };

  const ROUTES = {
    splash: 'pages/onboarding/splash.html',
    home: 'pages/home/home.html',
    calendar: 'pages/sessions/calendar.html',
    'session-create': 'pages/sessions/session-create.html',
    'session-detail': 'pages/sessions/session-detail.html',
    'match-setup': 'pages/matches/match-setup.html',
    'match-live': 'pages/matches/match-live.html',
    explore: 'pages/explore/explore.html',
    'venue-detail': 'pages/explore/venue-detail.html',
    club: 'pages/club/club.html',
    feed: 'pages/club/feed.html',
    'post-create': 'pages/club/post-create.html',
    'post-detail': 'pages/club/post-detail.html',
    leaderboard: 'pages/club/leaderboard.html',
    members: 'pages/club/members.html',
    wallet: 'pages/wallet/wallet.html',
    topup: 'pages/wallet/topup.html',
    'expense-create': 'pages/wallet/expense-create.html',
    approvals: 'pages/wallet/approvals.html',
    'debt-grace': 'pages/wallet/debt-grace.html',
    'member-access': 'pages/admin/member-access.html',
    'security-log': 'pages/admin/security-log.html',
    'audit-detail': 'pages/admin/audit-detail.html',
    profile: 'pages/profile/profile.html',
    // My clubs & QR invites
    clubs: 'pages/club/clubs.html',
    'club-create': 'pages/club/club-create.html',
    'club-invite': 'pages/club/club-invite.html',
    'club-discover': 'pages/club/club-discover.html',
    'club-join': 'pages/club/club-join.html',
    'session-invite': 'pages/sessions/session-invite.html',
    'session-join': 'pages/sessions/session-join.html',
    scan: 'pages/invite/scan.html',
    // Auth, onboarding, system & account (from Stitch round 2)
    login: 'pages/auth/login.html',
    otp: 'pages/auth/otp.html',
    'onboarding-profile': 'pages/onboarding/profile-setup.html',
    'onboarding-club': 'pages/onboarding/join-club.html',
    notifications: 'pages/system/notifications.html',
    search: 'pages/system/search.html',
    'system-states': 'pages/system/states.html',
    offline: 'pages/system/offline.html',
    settings: 'pages/profile/settings.html',
    'profile-edit': 'pages/profile/profile-edit.html',
    player: 'pages/profile/player.html',
    paywall: 'pages/billing/paywall.html',
  };
  const url = (r) => (ROUTES[r] ? new URL(ROUTES[r], ROOT).href : r);

  const NAV = [
    { key: 'home', label: 'Trang chủ', icon: 'home', route: 'home' },
    { key: 'sessions', label: 'Lịch đấu', icon: 'calendar_month', route: 'calendar' },
    { key: 'explore', label: 'Khám phá', icon: 'explore', route: 'explore' },
    { key: 'club', label: 'CLB', icon: 'groups', route: 'clubs', badge: true },
    { key: 'profile', label: 'Cá nhân', icon: 'person', route: 'profile' },
  ];
  const CLUB_TABS = [
    { key: 'overview', label: 'Tổng quan', route: 'club' },
    { key: 'feed', label: 'Bảng tin', route: 'feed' },
    { key: 'fund', label: 'Quỹ', route: 'wallet' },
    { key: 'ranking', label: 'Xếp hạng', route: 'leaderboard' },
    { key: 'members', label: 'Thành viên', route: 'members' },
  ];

  /* ───────── Formatting ───────── */
  const nf = new Intl.NumberFormat('vi-VN');
  const fmt = {
    int: (n) => nf.format(Math.round(n)),
    money: (n) => nf.format(Math.round(n)) + ' ₫',
    percent: (n) => Math.round(n) + '%',
    signed: (n) => (n > 0 ? '+' : '') + nf.format(Math.round(n)),
    dec: (n) => new Intl.NumberFormat('vi-VN', { minimumFractionDigits: 1, maximumFractionDigits: 1 }).format(n),
  };

  /* ───────── Navigation ───────── */
  function navigate(target, { back = false } = {}) {
    if (back) store.set('sc-nav-back', '1');
    location.href = url(target);
  }
  function goBack(fallback) {
    store.set('sc-nav-back', '1');
    const sameOrigin = document.referrer && new URL(document.referrer).origin === location.origin;
    if (sameOrigin && history.length > 1 && !fallback) history.back();
    else location.href = url(fallback || 'home');
  }

  /* ───────── Header ───────── */
  const BRAND_SVG = '<svg viewBox="0 0 24 24" fill="none"><path d="M12 21.2c1.6 0 2.7-1.2 2.7-2.6S13.6 16 12 16s-2.7 1.2-2.7 2.6 1.1 2.6 2.7 2.6Z" fill="#D4FF3A"/><path d="M9.6 16.4 5 4.2l3.4 1.2L12 3l3.6 2.4L19 4.2l-4.6 12.2" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/><path d="M12 3v13M8.4 5.4 10.6 16M15.6 5.4 13.4 16" stroke="#fff" stroke-opacity=".55" stroke-width="1.2"/><path d="M6.6 8.6c3.4 1 7.4 1 10.8 0" stroke="#1E5BFF" stroke-width="1.6" stroke-linecap="round"/></svg>';
  const ACTIONS = {
    search: { icon: 'search', label: 'Tìm kiếm', route: 'search' },
    scan: { icon: 'qr_code_scanner', label: 'Quét QR', route: 'scan' },
    bell: { icon: 'notifications', label: 'Thông báo', route: 'notifications', dot: true },
    more: { icon: 'more_horiz', label: 'Thêm', toast: 'Tuỳ chọn thêm' },
    share: { icon: 'ios_share', label: 'Chia sẻ', share: true },
    avatar: { avatar: true, label: 'Trang cá nhân', route: 'profile' },
    close: { icon: 'close', label: 'Đóng', close: true },
    settings: { icon: 'tune', label: 'Cài đặt', toast: 'Cài đặt — đang phát triển' },
  };
  function renderHeader(h) {
    const { title = '', kicker = '', back, actions = '' } = h.dataset;
    const extra = [...h.childNodes];
    h.classList.add('app-header');
    if (h.hasAttribute('data-dark')) h.classList.add('is-dark');
    if (back !== undefined) h.classList.add('has-back');
    const backIcon = PLATFORM === 'android' ? 'arrow_back' : 'arrow_back_ios_new';
    const lead = back !== undefined
      ? `<button class="icon-btn" data-header-back aria-label="Quay lại" style="margin-left:-8px"><span class="ms">${backIcon}</span></button>`
      : `<a class="brand-mark" href="${url('home')}" aria-label="SmashClub">${BRAND_SVG}</a>`;
    const acts = actions.split(',').map((a) => a.trim()).filter(Boolean).map((a) => {
      const A = ACTIONS[a]; if (!A) return '';
      if (A.avatar) return `<a class="icon-btn" href="${url(A.route)}" aria-label="${A.label}"><span class="avatar avatar-sm av-ink" style="width:32px;height:32px">TK</span></a>`;
      if (A.route) return `<a class="icon-btn" href="${url(A.route)}" aria-label="${A.label}"><span class="ms">${A.icon}</span>${A.dot ? '<i class="dot"></i>' : ''}</a>`;
      return `<button class="icon-btn" data-header-action="${a}" aria-label="${A.label}"><span class="ms">${A.icon}</span>${A.dot ? '<i class="dot"></i>' : ''}</button>`;
    }).join('');
    h.innerHTML = `<div class="app-header__bar">${lead}<div class="app-header__titles">${kicker ? `<span class="app-header__kicker">${kicker}</span>` : ''}<span class="app-header__title">${title}</span></div><div class="app-header__actions"></div></div>`;
    const slot = $('.app-header__actions', h);
    extra.forEach((n) => { if (n.nodeType === 1) slot.appendChild(n); });
    slot.insertAdjacentHTML('beforeend', acts);
    $('[data-header-back]', h)?.addEventListener('click', () => goBack(back && back !== 'auto' ? back : null));
    $$('[data-header-action]', h).forEach((b) => b.addEventListener('click', () => {
      const A = ACTIONS[b.dataset.headerAction];
      if (A.close) return goBack(back && back !== 'auto' ? back : null);
      if (A.share) {
        if (navigator.share) navigator.share({ title: document.title, url: location.href }).catch(() => {});
        else toast('Đã sao chép liên kết chia sẻ', 'link');
        return;
      }
      toast(A.toast, A.icon);
    }));
    const onScroll = () => h.classList.toggle('is-scrolled', scrollY > 4);
    addEventListener('scroll', onScroll, { passive: true }); onScroll();
  }

  /* ───────── Bottom nav ───────── */
  function renderNav(n) {
    const active = n.dataset.active;
    const idx = Math.max(0, NAV.findIndex((t) => t.key === active));
    n.classList.add('app-nav');
    n.innerHTML = `<div class="app-nav__bar"><i class="app-nav__pill"></i>${NAV.map((t, i) => `
      <a class="app-nav__item${i === idx ? ' is-active' : ''}" href="${url(t.route)}" data-nav-idx="${i}" ${i === idx ? 'aria-current="page"' : ''}>
        <span class="ms">${t.icon}</span><span class="lbl">${t.label}</span>${t.badge ? '<i class="badge"></i>' : ''}
      </a>`).join('')}</div>`;
    const pill = $('.app-nav__pill', n);
    const place = (i, animate) => {
      if (!animate) pill.style.transition = 'none';
      pill.style.transform = `translateX(${i * 100}%)`;
      if (!animate) { pill.offsetWidth; pill.style.transition = ''; }
    };
    const prev = parseInt(store.get('sc-nav-idx') ?? idx, 10);
    place(isNaN(prev) ? idx : prev, false);
    requestAnimationFrame(() => requestAnimationFrame(() => place(idx, true)));
    store.set('sc-nav-idx', idx);
    $$('.app-nav__item', n).forEach((a) => a.addEventListener('click', () => {
      const i = +a.dataset.navIdx; store.set('sc-nav-idx', idx); place(i, true);
      $$('.app-nav__item', n).forEach((x) => x.classList.toggle('is-active', x === a));
    }));
  }

  /* ───────── Club sub-tabs ───────── */
  function renderClubTabs(el) {
    const active = el.dataset.active;
    el.className = 'club-tabs';
    el.innerHTML = `<div class="club-tabs__row">${CLUB_TABS.map((t) => `<a href="${url(t.route)}" class="club-tabs__tab${t.key === active ? ' is-active' : ''}">${t.label}</a>`).join('')}<i class="club-tabs__bar"></i></div>`;
    const bar = $('.club-tabs__bar', el), cur = $('.is-active', el);
    if (cur) {
      requestAnimationFrame(() => {
        bar.style.width = cur.offsetWidth + 'px';
        bar.style.transform = `translateX(${cur.offsetLeft}px)`;
        cur.scrollIntoView({ inline: 'center', block: 'nearest' });
      });
    }
  }
  const clubTabCss = document.createElement('style');
  clubTabCss.textContent = `
    .club-tabs{margin:0 -16px}
    .club-tabs__row{position:relative;display:flex;gap:4px;overflow-x:auto;padding:0 12px;scrollbar-width:none;border-bottom:1px solid var(--line)}
    .club-tabs__tab{flex-shrink:0;padding:10px 10px 12px;font-size:13.5px;font-weight:700;color:var(--muted);transition:color .25s}
    .club-tabs__tab.is-active{color:var(--ink)}
    .club-tabs__bar{position:absolute;bottom:-1px;left:0;height:3px;border-radius:3px 3px 0 0;background:var(--court);transition:transform .5s var(--ease-spring),width .3s}`;
  document.head.appendChild(clubTabCss);

  /* ───────── Toast ───────── */
  let toastWrap;
  function toast(msg, icon = 'check_circle', ms = 2400) {
    if (!toastWrap) { toastWrap = document.createElement('div'); toastWrap.className = 'toast-wrap'; document.body.appendChild(toastWrap); }
    const t = document.createElement('div');
    t.className = 'toast'; t.innerHTML = `<span class="ms ms-fill">${icon}</span><span>${msg}</span>`;
    toastWrap.appendChild(t);
    setTimeout(() => { t.classList.add('is-out'); setTimeout(() => t.remove(), 400); }, ms);
  }

  /* ───────── Confetti ───────── */
  function confetti(n = 90) {
    if (reduced) return;
    const colors = ['#D4FF3A', '#1E5BFF', '#FFC83D', '#FF5A4E', '#ffffff'];
    const W = innerWidth;
    for (let i = 0; i < n; i++) {
      const p = document.createElement('i');
      p.className = 'confetti-piece';
      p.style.background = colors[i % colors.length];
      p.style.left = (W / 2 + (Math.random() - .5) * Math.min(W, 430)) + 'px';
      if (i % 3 === 0) p.style.borderRadius = '50%';
      document.body.appendChild(p);
      const x = (Math.random() - .5) * 260, y = innerHeight * (0.7 + Math.random() * 0.5), r = Math.random() * 900 - 450;
      p.animate([
        { transform: 'translate(0,0) rotate(0)', opacity: 1 },
        { transform: `translate(${x}px, ${y}px) rotate(${r}deg)`, opacity: 0.9, offset: .85 },
        { transform: `translate(${x * 1.1}px, ${y * 1.05}px) rotate(${r * 1.2}deg)`, opacity: 0 },
      ], { duration: 1600 + Math.random() * 1200, delay: Math.random() * 200, easing: 'cubic-bezier(.2,.6,.4,1)' }).onfinish = () => p.remove();
    }
  }

  /* ───────── Sheets ───────── */
  let backdrop;
  function openSheet(id) {
    const s = document.getElementById(id); if (!s) return;
    if (!backdrop) {
      backdrop = document.createElement('div'); backdrop.className = 'sheet-backdrop'; document.body.appendChild(backdrop);
      backdrop.addEventListener('click', () => $$('.sheet.is-open').forEach((x) => closeSheet(x.id)));
    }
    if (!$('.sheet__grip', s)) s.insertAdjacentHTML('afterbegin', '<div class="sheet__grip"></div>');
    requestAnimationFrame(() => { backdrop.classList.add('is-open'); s.classList.add('is-open'); });
    document.body.style.overflow = 'hidden';
    enableDrag(s);
    s.dispatchEvent(new CustomEvent('sheet:open'));
  }
  function closeSheet(id) {
    const s = document.getElementById(id); if (!s) return;
    s.classList.remove('is-open'); s.style.transform = '';
    if (!$$('.sheet.is-open').length) { backdrop?.classList.remove('is-open'); document.body.style.overflow = ''; }
    s.dispatchEvent(new CustomEvent('sheet:close'));
  }
  function enableDrag(s) {
    if (s._drag) return; s._drag = true;
    const grip = $('.sheet__grip', s); let y0 = null, dy = 0;
    grip.style.cursor = 'grab'; grip.style.padding = '6px 0'; grip.style.boxSizing = 'content-box'; grip.style.backgroundClip = 'content-box';
    grip.addEventListener('pointerdown', (e) => { y0 = e.clientY; s.style.transition = 'none'; grip.setPointerCapture(e.pointerId); });
    grip.addEventListener('pointermove', (e) => { if (y0 == null) return; dy = Math.max(0, e.clientY - y0); s.style.transform = `translateY(${dy}px)`; });
    grip.addEventListener('pointerup', () => { s.style.transition = ''; if (dy > 90) closeSheet(s.id); else s.style.transform = ''; y0 = null; dy = 0; });
  }

  /* ───────── Count-up & progress ───────── */
  function countUp(el) {
    const to = parseFloat(el.dataset.count), from = parseFloat(el.dataset.from || 0);
    const f = fmt[el.dataset.format || 'int'] || fmt.int;
    const dur = reduced ? 0 : +(el.dataset.duration || 1200);
    const t0 = performance.now();
    const tick = (t) => {
      const k = dur ? Math.min(1, (t - t0) / dur) : 1;
      const e = 1 - Math.pow(1 - k, 4);
      el.textContent = (el.dataset.prefix || '') + f(from + (to - from) * e) + (el.dataset.suffix || '');
      if (k < 1) requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  }

  /* ───────── Reveal (stagger) ───────── */
  function setupReveal() {
    const main = $('.app-main');
    const targets = [];
    if (main && !main.hasAttribute('data-no-reveal')) targets.push(...[...main.children].filter((c) => !c.matches('script,style,template,[data-no-reveal]')));
    $$('[data-reveal]').forEach((el) => targets.includes(el) || targets.push(el));
    $$('[data-reveal-children]').forEach((p) => [...p.children].forEach((c) => targets.includes(c) || targets.push(c)));
    targets.forEach((el) => el.classList.add('reveal'));
    let batch = 0, timer;
    const io = new IntersectionObserver((entries) => {
      entries.forEach((en) => {
        if (!en.isIntersecting) return;
        const el = en.target; io.unobserve(el);
        el.style.setProperty('--d', Math.min(batch++ * 60, 480) + 'ms');
        clearTimeout(timer); timer = setTimeout(() => (batch = 0), 120);
        el.classList.add('is-in');
        $$('[data-count]', el).forEach(countUp);
        $$('[data-progress]', el).forEach((p) => setTimeout(() => (p.style.width = p.dataset.progress + '%'), 150));
      });
    }, { rootMargin: '0px 0px -6% 0px' });
    targets.forEach((el) => io.observe(el));
    // Count/progress elements outside reveal targets
    const io2 = new IntersectionObserver((entries) => entries.forEach((en) => {
      if (!en.isIntersecting) return; io2.unobserve(en.target);
      if (en.target.dataset.count !== undefined) countUp(en.target);
      if (en.target.dataset.progress !== undefined) en.target.style.width = en.target.dataset.progress + '%';
    }));
    $$('[data-count],[data-progress]').forEach((el) => { if (!el.closest('.reveal')) io2.observe(el); });
  }

  /* ───────── 3D tilt ───────── */
  function setupTilt(el) {
    if (reduced) return;
    const max = +(el.dataset.tilt || 7);
    if (!$('.tilt-glare', el)) el.insertAdjacentHTML('beforeend', '<i class="tilt-glare"></i>');
    const parent = el.parentElement; if (parent) parent.style.perspective = parent.style.perspective || '900px';
    el.addEventListener('pointermove', (e) => {
      const r = el.getBoundingClientRect();
      const px = (e.clientX - r.left) / r.width, py = (e.clientY - r.top) / r.height;
      el.classList.add('is-tilting');
      el.style.transform = `rotateY(${(px - .5) * max * 2}deg) rotateX(${(.5 - py) * max * 2}deg) translateZ(0)`;
      el.style.setProperty('--gx', px * 100 + '%'); el.style.setProperty('--gy', py * 100 + '%');
    });
    const reset = () => { el.classList.remove('is-tilting'); el.style.transform = ''; };
    el.addEventListener('pointerleave', reset); el.addEventListener('pointercancel', reset);
  }

  /* ───────── Segmented control & chip groups ───────── */
  function setupSeg(seg) {
    const btns = $$('button', seg);
    const thumb = document.createElement('i'); thumb.className = 'seg__thumb'; seg.prepend(thumb);
    const group = seg.dataset.segFor;
    const select = (b, animate = true) => {
      btns.forEach((x) => x.classList.toggle('is-active', x === b));
      if (!animate) thumb.style.transition = 'none';
      thumb.style.width = b.offsetWidth + 'px';
      thumb.style.transform = `translateX(${b.offsetLeft - 4}px)`;
      if (!animate) { thumb.offsetWidth; thumb.style.transition = ''; }
      if (group) $$(`[data-seg-panel^="${group}:"]`).forEach((p) => { p.hidden = p.dataset.segPanel !== `${group}:${b.dataset.seg}`; if (!p.hidden) $$('[data-progress]', p).forEach((x) => (x.style.width = x.dataset.progress + '%')); });
      seg.dispatchEvent(new CustomEvent('seg:change', { detail: b.dataset.seg }));
    };
    const initial = btns.find((b) => b.dataset.seg === new URLSearchParams(location.search).get(group)) || btns.find((b) => b.classList.contains('is-active')) || btns[0];
    requestAnimationFrame(() => select(initial, false));
    btns.forEach((b) => b.addEventListener('click', () => select(b)));
  }
  function setupChipGroup(g) {
    const multi = g.dataset.chipGroup === 'multi';
    $$('.chip-select, button.chip', g).forEach((c) => c.addEventListener('click', () => {
      if (multi) c.classList.toggle('is-active');
      else $$('.chip-select, button.chip', g).forEach((x) => x.classList.toggle('is-active', x === c));
      c.classList.remove('pop'); c.offsetWidth; c.classList.add('pop');
    }));
  }

  /* ───────── Range fill ───────── */
  function setupRange(r) {
    const upd = () => r.style.setProperty('--p', ((r.value - r.min) / (r.max - r.min)) * 100 + '%');
    r.addEventListener('input', upd); upd();
  }

  /* ───────── Global click delegation ───────── */
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-sheet-open],[data-sheet-close],[data-href],[data-toast],[data-confetti],[data-success]');
    // ripple
    const btn = e.target.closest('.btn');
    if (btn && !reduced && PLATFORM === 'android') { // Material ripple + haptic tick (Android only; iOS uses press-dim in CSS)
      const r = btn.getBoundingClientRect(), d = Math.max(r.width, r.height);
      const s = document.createElement('i'); s.className = 'ripple';
      s.style.cssText = `width:${d}px;height:${d}px;left:${e.clientX - r.left - d / 2}px;top:${e.clientY - r.top - d / 2}px`;
      btn.appendChild(s); setTimeout(() => s.remove(), 650);
      navigator.vibrate?.(6);
    }
    if (!t) return;
    if (t.dataset.sheetClose !== undefined) { const s = t.closest('.sheet'); closeSheet(t.dataset.sheetClose || s?.id); }
    if (t.dataset.sheetOpen) { e.preventDefault(); openSheet(t.dataset.sheetOpen); return; }
    const href = t.dataset.href || (t.tagName === 'A' ? t.getAttribute('href') : null);
    if (t.dataset.success !== undefined) {
      e.preventDefault();
      if (t.dataset.confetti !== undefined) confetti();
      toast(t.dataset.success || 'Thành công', t.dataset.toastIcon || 'check_circle');
      if (href) setTimeout(() => (location.href = new URL(href, location.href).href), +(t.dataset.delay || 1100));
      return;
    }
    if (t.dataset.confetti !== undefined) confetti();
    if (t.dataset.toast !== undefined) { e.preventDefault(); toast(t.dataset.toast, t.dataset.toastIcon || 'info'); return; }
    if (t.dataset.href) { e.preventDefault(); if (t.dataset.back !== undefined) store.set('sc-nav-back', '1'); location.href = new URL(t.dataset.href, location.href).href; }
  });
  // Unwired links: href="#" → friendly toast instead of jumping to top
  document.addEventListener('click', (e) => {
    const a = e.target.closest('a[href="#"]');
    if (a && !a.dataset.toast && !a.dataset.sheetOpen) { e.preventDefault(); toast('Tính năng sẽ có ở bản sau', 'construction'); }
  });

  /* ───────── Simulated device chrome (html.sim, see theme.js boot) ───────── */
  function renderDeviceChrome() {
    if (!document.documentElement.classList.contains('sim')) return;
    const ios = PLATFORM === 'ios';
    const sb = document.createElement('div');
    sb.className = 'sim-statusbar'; sb.setAttribute('aria-hidden', 'true');
    sb.innerHTML = `<span class="sb-time"></span><i class="cutout"></i><span class="sb-icons">${ios
      ? '<span class="ms">signal_cellular_alt</span><span class="ms">wifi</span><span class="ms">battery_full</span>'
      : '<span class="ms">wifi</span><span class="ms">signal_cellular_4_bar</span><span class="ms">battery_full</span>'}</span>`;
    const hb = document.createElement('i'); hb.className = 'sim-homebar'; hb.setAttribute('aria-hidden', 'true');
    document.body.append(sb, hb);
    const t = $('.sb-time', sb);
    const tick = () => { const d = new Date(); t.textContent = `${d.getHours()}:${String(d.getMinutes()).padStart(2, '0')}`; };
    tick(); setInterval(tick, 15000);
  }

  /* ───────── Init ───────── */
  function init() {
    renderDeviceChrome();
    $$('[data-app-header]').forEach(renderHeader);
    $$('[data-app-nav]').forEach(renderNav);
    $$('[data-club-tabs]').forEach(renderClubTabs);
    if (!$('[data-app-nav]')) document.body.classList.add('no-nav');
    if (!$('[data-app-header]')) document.body.classList.add('no-header');
    bind(document);
    setupReveal();
    const openId = new URLSearchParams(location.search).get('sheet');
    if (openId) setTimeout(() => openSheet(openId), 350);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();

  /* Wire interactive widgets inside a subtree (call SC.bind(el) after injecting markup). Idempotent. */
  function bind(root = document) {
    const q = (sel) => [...(root !== document && root.matches(sel) ? [root] : []), ...root.querySelectorAll(sel)];
    const once = (el, fn) => { if (!el._scBound) { el._scBound = true; fn(el); } };
    q('.seg').filter((el) => el.querySelector('button')).forEach((el) => once(el, setupSeg));
    q('[data-chip-group]').forEach((el) => once(el, setupChipGroup));
    q('input[type=range].range').forEach((el) => once(el, setupRange));
    q('[data-tilt]').forEach((el) => once(el, setupTilt));
  }

  window.SC = { platform: PLATFORM, bind, ROUTES, url, navigate, goBack, toast, confetti, openSheet, closeSheet, countUp, fmt, param: (k) => new URLSearchParams(location.search).get(k), reduced };
})();
