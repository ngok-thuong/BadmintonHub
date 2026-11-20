/* Real, scannable QR codes for invites (wraps qrcodejs 1.0.0, global QRCode).
 * Include:
 *   <script src="https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js" defer></script>
 *   <script src="../../assets/js/qr.js" defer></script>
 * Declarative: <div data-qr="https://smashclub.app/s/8QXK2M" data-qr-size="220" [data-qr-logo]></div>
 * JS:          SCQR.render(el, text, { size, logo })  → re-render with new text (e.g. after "Tạo mã mới")
 * Note: smashclub.app is a PLACEHOLDER domain for the prototype.
 */
(() => {
  'use strict';
  const LOGO = '<svg viewBox="0 0 24 24" fill="none" width="62%" height="62%"><path d="M12 21.2c1.6 0 2.7-1.2 2.7-2.6S13.6 16 12 16s-2.7 1.2-2.7 2.6 1.1 2.6 2.7 2.6Z" fill="#D4FF3A"/><path d="M9.6 16.4 5 4.2l3.4 1.2L12 3l3.6 2.4L19 4.2l-4.6 12.2" stroke="#fff" stroke-width="1.6" stroke-linejoin="round"/><path d="M6.6 8.6c3.4 1 7.4 1 10.8 0" stroke="#1E5BFF" stroke-width="1.6" stroke-linecap="round"/></svg>';
  const css = document.createElement('style');
  css.textContent = `
    .scqr{position:relative;display:inline-grid;place-items:center;padding:14px;background:#fff;border-radius:22px;box-shadow:0 1px 2px rgba(11,16,38,.06),0 18px 40px -18px rgba(11,16,38,.35)}
    .scqr__code img,.scqr__code canvas{display:block;width:100%!important;height:auto!important;image-rendering:pixelated}
    .scqr__logo{position:absolute;left:50%;top:50%;width:22%;aspect-ratio:1;transform:translate(-50%,-50%);border-radius:24%;background:#0B1026;display:grid;place-items:center;box-shadow:0 0 0 5px #fff}
    .scqr__scan{position:absolute;left:14px;right:14px;height:3px;top:14px;border-radius:3px;background:linear-gradient(90deg,transparent,#D4FF3A,transparent);box-shadow:0 0 14px 3px rgba(212,255,58,.65);animation:scqr-scan 2.6s cubic-bezier(.45,0,.55,1) infinite}
    @keyframes scqr-scan{0%,100%{transform:translateY(0)}50%{transform:translateY(calc(var(--s) - 3px))}}
    .scqr.is-refresh .scqr__code{animation:scqr-in .6s cubic-bezier(.34,1.56,.64,1)}
    @keyframes scqr-in{0%{transform:scale(.6) rotate(-8deg);opacity:0;filter:blur(6px)}100%{transform:none;opacity:1;filter:none}}
    @media (prefers-reduced-motion:reduce){.scqr__scan{display:none}}`;
  document.head.appendChild(css);

  function render(el, text, opts = {}) {
    const size = +(opts.size || el.dataset.qrSize || 220);
    const logo = opts.logo ?? el.hasAttribute('data-qr-logo');
    const scan = opts.scan ?? !el.hasAttribute('data-qr-noscan');
    el.classList.add('scqr');
    const first = !el.querySelector('.scqr__code');
    el.innerHTML = `<div class="scqr__code" style="width:${size}px"></div>${logo ? `<span class="scqr__logo">${LOGO}</span>` : ''}${scan ? `<i class="scqr__scan" style="--s:${size}px"></i>` : ''}`;
    const box = el.querySelector('.scqr__code');
    if (window.QRCode) {
      new window.QRCode(box, { text, width: size * 2, height: size * 2, colorDark: '#0B1026', colorLight: '#ffffff', correctLevel: window.QRCode.CorrectLevel.H });
    } else {
      box.innerHTML = `<div style="width:${size}px;height:${size}px;display:grid;place-items:center;border:2px dashed #C5C9D8;border-radius:12px;font:600 12px 'Be Vietnam Pro';color:#6B7290;text-align:center;padding:16px">Không tải được QR<br>${text}</div>`;
    }
    el.dataset.qr = text;
    if (!first) { el.classList.remove('is-refresh'); el.offsetWidth; el.classList.add('is-refresh'); }
  }
  function init() { document.querySelectorAll('[data-qr]').forEach((el) => render(el, el.dataset.qr)); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
  window.SCQR = { render };
})();
