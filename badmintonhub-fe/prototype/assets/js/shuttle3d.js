/* Procedural 3D shuttlecock (Three.js r128, global THREE).
 * Usage: <div data-shuttle3d data-variant="hero|mini" data-interactive style="height:280px"></div>
 * Include: <script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
 *          <script src="../../assets/js/shuttle3d.js" defer></script>
 * API: SC3D.mount(el, opts) → { smash(), destroy() }
 */
(() => {
  'use strict';
  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const FALLBACK = '<svg viewBox="0 0 120 120" width="60%" height="60%" fill="none"><circle cx="60" cy="96" r="14" fill="#fff"/><path d="M48 90 26 18l17 6 17-12 17 12 17-6-22 72" stroke="#D4FF3A" stroke-width="3" stroke-linejoin="round"/><path d="M33 44c18 6 36 6 54 0" stroke="#1E5BFF" stroke-width="3" stroke-linecap="round"/></svg>';

  function webglOK() {
    try { const c = document.createElement('canvas'); return !!(window.WebGLRenderingContext && (c.getContext('webgl') || c.getContext('experimental-webgl'))); } catch (e) { return false; }
  }

  function buildShuttle(T) {
    const g = new T.Group();
    // Cork: hemisphere (rounded nose pointing down) + short cylinder + leather band
    const corkMat = new T.MeshStandardMaterial({ color: 0xfaf7f0, roughness: 0.55, metalness: 0 });
    const nose = new T.Mesh(new T.SphereGeometry(0.42, 40, 20, 0, Math.PI * 2, Math.PI / 2, Math.PI / 2), corkMat);
    g.add(nose);
    const base = new T.Mesh(new T.CylinderGeometry(0.42, 0.42, 0.22, 40, 1, true), corkMat);
    base.position.y = 0.11; g.add(base);
    const band = new T.Mesh(new T.CylinderGeometry(0.43, 0.43, 0.1, 40, 1, true), new T.MeshStandardMaterial({ color: 0x1e5bff, roughness: 0.35, metalness: 0.2 }));
    band.position.y = 0.17; g.add(band);
    const cap = new T.Mesh(new T.CircleGeometry(0.42, 40), new T.MeshStandardMaterial({ color: 0xe9e4d8, roughness: 0.8 }));
    cap.rotation.x = -Math.PI / 2; cap.position.y = 0.22; g.add(cap);

    // Feather skirt: 16 vanes on a cone
    const N = 16, rBase = 0.36, rTop = 1.0, H = 1.55;
    const tilt = Math.atan2(rTop - rBase, H);
    const vane = new T.Shape();
    vane.moveTo(-0.035, 0); vane.lineTo(0.035, 0);
    vane.bezierCurveTo(0.12, 0.55, 0.2, 1.05, 0.2, 1.38);
    vane.quadraticCurveTo(0.1, 1.5, 0, 1.6);
    vane.quadraticCurveTo(-0.1, 1.5, -0.2, 1.38);
    vane.bezierCurveTo(-0.2, 1.05, -0.12, 0.55, -0.035, 0);
    const vaneGeo = new T.ShapeGeometry(vane, 24);
    const featherMat = new T.MeshStandardMaterial({ color: 0xffffff, roughness: 0.75, metalness: 0, side: T.DoubleSide, transparent: true, opacity: 0.94 });
    const shaftMat = new T.MeshStandardMaterial({ color: 0xdedbd2, roughness: 0.6 });
    const shaftGeo = new T.CylinderGeometry(0.012, 0.018, 1.62, 6);
    for (let i = 0; i < N; i++) {
      const a = (i / N) * Math.PI * 2;
      const pivot = new T.Group();
      pivot.rotation.y = a;
      const arm = new T.Group();
      arm.position.set(0, 0.2, rBase);
      arm.rotation.x = tilt;
      const f = new T.Mesh(vaneGeo, featherMat);
      f.rotation.y = 0.18; // slight overlap twist
      arm.add(f);
      const s = new T.Mesh(shaftGeo, shaftMat); s.position.y = 0.81; arm.add(s);
      pivot.add(arm); g.add(pivot);
    }
    // Two thread rings binding the shafts
    const ring = (y, r, color) => {
      const m = new T.Mesh(new T.TorusGeometry(r, 0.018, 8, 64), new T.MeshStandardMaterial({ color, roughness: 0.4, emissive: color, emissiveIntensity: 0.25 }));
      m.rotation.x = Math.PI / 2; m.position.y = y; g.add(m);
    };
    ring(0.2 + 0.55 * Math.cos(tilt), rBase + 0.55 * Math.sin(tilt) + 0.01, 0xd4ff3a);
    ring(0.2 + 0.85 * Math.cos(tilt), rBase + 0.85 * Math.sin(tilt) + 0.01, 0xd4ff3a);
    g.position.y = -0.55;
    const wrap = new T.Group(); wrap.add(g);
    return wrap;
  }

  function mount(el, opts = {}) {
    const T = window.THREE;
    if (!T || !webglOK()) { el.innerHTML = `<div class="shuttle-fallback float">${FALLBACK}</div>`; return { smash() {}, destroy() {} }; }
    const variant = opts.variant || el.dataset.variant || 'hero';
    const interactive = opts.interactive ?? el.hasAttribute('data-interactive');

    const renderer = new T.WebGLRenderer({ antialias: true, alpha: true });
    renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 2));
    renderer.outputEncoding = T.sRGBEncoding;
    el.appendChild(renderer.domElement);
    const scene = new T.Scene();
    const camera = new T.PerspectiveCamera(variant === 'mini' ? 30 : 34, 1, 0.1, 50);
    camera.position.set(0, 0.2, variant === 'mini' ? 6.2 : 6.6);

    scene.add(new T.HemisphereLight(0xdfe8ff, 0x0b1026, 0.9));
    const key = new T.DirectionalLight(0xffffff, 1.1); key.position.set(3, 4, 5); scene.add(key);
    const rim = new T.PointLight(0xd4ff3a, 1.4, 12); rim.position.set(-3, 1.5, -2); scene.add(rim);
    const blue = new T.PointLight(0x1e5bff, 1.6, 12); blue.position.set(3, -2, 1); scene.add(blue);

    const shuttle = buildShuttle(T);
    shuttle.rotation.z = variant === 'mini' ? -0.55 : -0.35;
    scene.add(shuttle);

    // Speed trail particles (hero only)
    let trail = null;
    if (variant === 'hero') {
      const n = 80, pos = new Float32Array(n * 3);
      for (let i = 0; i < n; i++) { pos[i * 3] = (Math.random() - .5) * 6; pos[i * 3 + 1] = (Math.random() - .5) * 4; pos[i * 3 + 2] = -1 - Math.random() * 3; }
      const geo = new T.BufferGeometry(); geo.setAttribute('position', new T.BufferAttribute(pos, 3));
      trail = new T.Points(geo, new T.PointsMaterial({ color: 0xd4ff3a, size: 0.035, transparent: true, opacity: 0.7 }));
      scene.add(trail);
    }

    const resize = () => {
      const w = el.clientWidth || 200, h = el.clientHeight || 200;
      renderer.setSize(w, h, false); camera.aspect = w / h; camera.updateProjectionMatrix();
    };
    const ro = new ResizeObserver(resize); ro.observe(el); resize();

    // Interaction: drag to spin with inertia
    let vy = 0.012, vx = 0, dragging = false, lx = 0, ly = 0, tiltX = 0;
    if (interactive) {
      const c = renderer.domElement;
      c.addEventListener('pointerdown', (e) => { dragging = true; lx = e.clientX; ly = e.clientY; c.setPointerCapture(e.pointerId); });
      c.addEventListener('pointermove', (e) => { if (!dragging) return; vy = (e.clientX - lx) * 0.006; vx = (e.clientY - ly) * 0.004; lx = e.clientX; ly = e.clientY; });
      c.addEventListener('pointerup', () => (dragging = false));
      c.addEventListener('dblclick', () => api.smash());
    }

    // Intro: swoop in along an arc
    let intro = reduced ? 1 : 0, smashT = 1;
    let running = true, raf;
    const io = new IntersectionObserver(([en]) => { running = en.isIntersecting; if (running) loop(); });
    io.observe(el);
    const clock = new T.Clock();
    function loop() {
      cancelAnimationFrame(raf);
      if (!running) return;
      raf = requestAnimationFrame(loop);
      const dt = Math.min(clock.getDelta(), 0.05), t = clock.elapsedTime;
      if (intro < 1) {
        intro = Math.min(1, intro + dt / 1.4);
        const k = 1 - Math.pow(1 - intro, 3);
        shuttle.position.set((1 - k) * 3.2, Math.sin(k * Math.PI) * 0.8 + (1 - k) * 1.5, (1 - k) * -3);
        shuttle.rotation.y += dt * 10 * (1 - k);
      }
      if (smashT < 1) {
        smashT = Math.min(1, smashT + dt / 0.9);
        const k = smashT, s = Math.sin(k * Math.PI);
        shuttle.position.x = -s * 1.2; shuttle.position.y = s * 0.6;
        shuttle.rotation.y += dt * 22 * (1 - k);
        shuttle.scale.setScalar(1 + s * 0.18);
      }
      if (!dragging) { vy += (0.012 - vy) * 0.02; vx *= 0.94; }
      shuttle.rotation.y += vy;
      tiltX = Math.max(-0.6, Math.min(0.6, tiltX + vx * 0.5));
      shuttle.rotation.x = tiltX + Math.sin(t * 0.9) * 0.08;
      if (intro >= 1 && smashT >= 1 && !reduced) shuttle.position.y = Math.sin(t * 1.4) * 0.12;
      if (trail) { trail.rotation.z = t * 0.03; trail.position.x = Math.sin(t * 0.4) * 0.2; }
      renderer.render(scene, camera);
    }
    loop();

    const api = {
      smash() { smashT = 0; vy = 0.35; },
      destroy() { running = false; cancelAnimationFrame(raf); ro.disconnect(); io.disconnect(); renderer.dispose(); el.innerHTML = ''; },
    };
    el._shuttle = api;
    return api;
  }

  function autoInit() { document.querySelectorAll('[data-shuttle3d]').forEach((el) => el._shuttle || mount(el)); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', autoInit); else autoInit();
  window.SC3D = { mount };
})();
