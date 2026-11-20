/* SmashClub "Rally" design tokens — Tailwind CDN config.
 * Load AFTER https://cdn.tailwindcss.com/3.4.17 and BEFORE any markup renders.
 * Source of truth: docs/design/DESIGN-SYSTEM.md
 */
/* Boot: mark back-navigation before first paint so the view transition runs in reverse. */
try { if (sessionStorage.getItem('sc-nav-back') === '1') { document.documentElement.classList.add('nav-back'); sessionStorage.removeItem('sc-nav-back'); } } catch (e) {}

/* Boot: platform + device simulation (DESIGN-SYSTEM §4.2), before first paint.
 *   ?platform=ios|android  forces the platform style
 *   ?device=iphone|android simulates a phone (status bar, Dynamic Island / punch-hole, home bar) — used by index.html frames
 *   ?device=none           clears the simulation
 * Without overrides the platform comes from the user agent; real devices use env(safe-area-inset-*). */
(function () {
  var html = document.documentElement, q = new URLSearchParams(location.search), get = function (k) { try { return sessionStorage.getItem(k); } catch (e) { return null; } }, set = function (k, v) { try { v == null ? sessionStorage.removeItem(k) : sessionStorage.setItem(k, v); } catch (e) {} };
  var DEVICES = { iphone: { platform: 'ios', top: 59, bottom: 34 }, android: { platform: 'android', top: 36, bottom: 20 } };
  var dev = q.get('device'); if (dev === 'none') { set('sc-device', null); set('sc-platform', null); dev = null; } else if (dev) set('sc-device', dev); else dev = get('sc-device');
  var plat = q.get('platform'); if (plat) set('sc-platform', plat); else if (q.get('device')) set('sc-platform', null); else plat = get('sc-platform');
  // Desktop preview (not a real phone/tablet): always simulate a device so the Dynamic Island & insets are visible.
  var realMobile = /iPhone|iPad|iPod|Android/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  if (!dev && !realMobile) dev = (plat === 'android') ? 'android' : 'iphone';
  var D = DEVICES[dev];
  if (!plat) plat = D ? D.platform : (/iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1) ? 'ios' : (/Android/.test(navigator.userAgent) ? 'android' : 'ios'));
  html.dataset.platform = plat;
  if (D) { html.classList.add('sim'); html.dataset.device = dev; html.style.setProperty('--sim-t', D.top + 'px'); html.style.setProperty('--sim-b', D.bottom + 'px'); }
})();

tailwind.config = {
  theme: {
    extend: {
      colors: {
        ink:   { 950: '#070A1A', 900: '#0B1026', 800: '#141B3A', 700: '#232B52', 600: '#3A4370', 500: '#6B7290', 400: '#9AA0B8', 300: '#C5C9D8', 200: '#E4E7F0', 100: '#EEF0F6', 50: '#F5F6FA' },
        court: { 700: '#0F3FCC', 600: '#1E5BFF', 500: '#3D74FF', 400: '#6B95FF', 200: '#C7D6FF', 100: '#E6EDFF', 50: '#F2F6FF' },
        lime:  { 600: '#7FA300', 500: '#B8E62E', 400: '#D4FF3A', 200: '#EBFF9E', 100: '#F4FFD1' },
        coral: { 600: '#E0392D', 500: '#FF5A4E', 200: '#FFC2BC', 100: '#FFE9E6' },
        gold:  { 600: '#C98A00', 500: '#FFB800', 400: '#FFC83D', 100: '#FFF4D1' },
        paper: '#F5F6FA',
        line:  '#E4E7F0',
        muted: '#6B7290',
      },
      fontFamily: {
        display: ['"Be Vietnam Pro"', 'system-ui', 'sans-serif'],
        body:    ['"Be Vietnam Pro"', 'system-ui', 'sans-serif'],
        num:     ['"Space Grotesk"', '"Be Vietnam Pro"', 'monospace'],
      },
      fontSize: {
        'display': ['34px', { lineHeight: '38px', letterSpacing: '-0.035em', fontWeight: '800' }],
        'h1':      ['26px', { lineHeight: '32px', letterSpacing: '-0.025em', fontWeight: '800' }],
        'h2':      ['20px', { lineHeight: '26px', letterSpacing: '-0.015em', fontWeight: '700' }],
        'h3':      ['16px', { lineHeight: '22px', letterSpacing: '-0.01em',  fontWeight: '700' }],
        'body':    ['14px', { lineHeight: '20px' }],
        'small':   ['12px', { lineHeight: '16px' }],
        'micro':   ['10.5px', { lineHeight: '14px', letterSpacing: '0.06em', fontWeight: '700' }],
        'score':   ['56px', { lineHeight: '56px', letterSpacing: '-0.04em', fontWeight: '700' }],
        'money':   ['32px', { lineHeight: '36px', letterSpacing: '-0.03em', fontWeight: '700' }],
      },
      borderRadius: { card: '20px', btn: '14px', sheet: '28px' },
      boxShadow: {
        card: '0 1px 2px rgba(11,16,38,.04), 0 8px 24px -12px rgba(11,16,38,.14)',
        lift: '0 2px 4px rgba(11,16,38,.06), 0 18px 40px -16px rgba(11,16,38,.28)',
        glow: '0 0 0 1px rgba(212,255,58,.45), 0 10px 30px -8px rgba(212,255,58,.55)',
        court:'0 10px 30px -10px rgba(30,91,255,.55)',
      },
      transitionTimingFunction: { spring: 'cubic-bezier(.34,1.56,.64,1)', out: 'cubic-bezier(.16,1,.3,1)' },
    },
  },
};
