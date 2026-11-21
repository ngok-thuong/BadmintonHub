// Real 3D shuttlecock rendered with a tiny dependency-free renderer (perspective projection + painter's algorithm
// + Lambert shading). Port of prototype/assets/js/shuttle3d.js (Three.js) so it runs on iOS, Android and web.
//
//   Shuttle3D(variant: ShuttleVariant.hero, interactive: true, controller: c)   // c.smash()
//
// - Drag to spin with inertia, double-tap to smash, idle auto-rotate + float bob.
// - Hero variant: swoops in along an arc + lime speed particles. Mini variant: compact, tilted.
// - Respects reduced motion (MediaQuery.disableAnimations).
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

enum ShuttleVariant { hero, mini }

class Shuttle3DController extends ChangeNotifier {
  int _smashTick = 0;
  void smash() {
    _smashTick++;
    notifyListeners();
  }
}

class Shuttle3D extends StatefulWidget {
  const Shuttle3D({super.key, this.variant = ShuttleVariant.hero, this.interactive = false, this.controller});
  final ShuttleVariant variant;
  final bool interactive;
  final Shuttle3DController? controller;

  @override
  State<Shuttle3D> createState() => _Shuttle3DState();
}

class _Shuttle3DState extends State<Shuttle3D> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _scene = _ShuttleScene();
  Duration _last = Duration.zero;
  double _t = 0; // seconds since start
  double _yaw = 0, _vy = .72; // rad, rad/s
  double _tiltX = 0, _vx = 0;
  double _intro = 0; // 0..1
  double _smashT = 1; // 0..1
  bool _dragging = false;
  int _seenSmash = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    widget.controller?.addListener(_onController);
  }

  @override
  void didUpdateWidget(Shuttle3D old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?.removeListener(_onController);
      widget.controller?.addListener(_onController);
    }
  }

  void _onController() {
    final c = widget.controller!;
    if (c._smashTick != _seenSmash) {
      _seenSmash = c._smashTick;
      _smash();
    }
  }

  void _smash() {
    _smashT = 0;
    _vy = 21;
  }

  void _tick(Duration now) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dt = math.min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    _t += dt;
    if (reduced) {
      _intro = 1;
      _smashT = 1;
    }
    if (_intro < 1) {
      _intro = math.min(1, _intro + dt / 1.4);
      _yaw += dt * 10 * (1 - _intro);
    }
    if (_smashT < 1) {
      _smashT = math.min(1, _smashT + dt / .9);
      _yaw += dt * 22 * (1 - _smashT);
    }
    if (!_dragging) {
      _vy += (.72 - _vy) * math.min(1, dt * 1.2);
      _vx *= math.pow(.02, dt).toDouble();
    }
    _yaw += _vy * dt;
    _tiltX = (_tiltX + _vx * dt * .5).clamp(-.6, .6);
    setState(() {});
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    _ticker.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final hero = widget.variant == ShuttleVariant.hero;
    final introK = 1 - math.pow(1 - _intro, 3).toDouble();
    final smashS = math.sin(_smashT * math.pi);
    final bob = (_intro >= 1 && _smashT >= 1) ? math.sin(_t * 1.4) * .12 : 0.0;
    final pose = _Pose(
      yaw: _yaw,
      pitch: _tiltX + math.sin(_t * .9) * .08,
      roll: hero ? -.35 : -.55,
      tx: (1 - introK) * 3.2 - smashS * 1.2,
      ty: math.sin(introK * math.pi) * .8 + (1 - introK) * 1.5 + smashS * .6 + bob,
      tz: (1 - introK) * -3,
      scale: 1 + smashS * .18,
      camera: hero ? 6.6 : 6.2,
      fov: hero ? 34 : 30,
    );
    Widget paint = RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ShuttlePainter(scene: _scene, pose: pose, particles: hero ? _ShuttleScene.trail : const [], time: _t),
      ),
    );
    if (!widget.interactive) return paint;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => _dragging = true,
      onPanUpdate: (d) {
        // Same feel as the Three.js version: 0.006 rad/px/frame yaw, 0.004 rad/px/frame tilt (at 60 fps).
        _vy = d.delta.dx * .36;
        _vx = d.delta.dy * .24;
      },
      onPanEnd: (_) => _dragging = false,
      onDoubleTap: _smash,
      child: paint,
    );
  }
}

class _Pose {
  const _Pose({required this.yaw, required this.pitch, required this.roll, required this.tx, required this.ty, required this.tz, required this.scale, required this.camera, required this.fov});
  final double yaw, pitch, roll, tx, ty, tz, scale, camera, fov;
}

class _V {
  const _V(this.x, this.y, this.z);
  final double x, y, z;
  _V operator +(_V o) => _V(x + o.x, y + o.y, z + o.z);
  _V operator -(_V o) => _V(x - o.x, y - o.y, z - o.z);
  _V operator *(double k) => _V(x * k, y * k, z * k);
  _V cross(_V o) => _V(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double dot(_V o) => x * o.x + y * o.y + z * o.z;
  double get length => math.sqrt(x * x + y * y + z * z);
  _V norm() {
    final l = length;
    return l == 0 ? this : _V(x / l, y / l, z / l);
  }

  // Three.js rotation conventions (right-handed).
  _V rx(double a) {
    final c = math.cos(a), s = math.sin(a);
    return _V(x, y * c - z * s, y * s + z * c);
  }

  _V ry(double a) {
    final c = math.cos(a), s = math.sin(a);
    return _V(x * c + z * s, y, -x * s + z * c);
  }

  _V rz(double a) {
    final c = math.cos(a), s = math.sin(a);
    return _V(x * c - y * s, x * s + y * c, z);
  }
}

enum _Mat { cork, corkCap, band, feather, ring, shaft }

/// A filled polygon. [normal] is the smooth (analytic) shading normal in model space; [twoSided] mirrors
/// THREE.DoubleSide (feathers), otherwise back faces are culled like THREE.FrontSide.
class _Face {
  _Face(this.pts, this.mat, this.normal, {this.twoSided = false});
  final List<_V> pts;
  final _Mat mat;
  final _V normal;
  final bool twoSided;
}

/// A stroked segment (feather shafts, thread rings), depth-sorted together with the faces.
class _Seg {
  const _Seg(this.a, this.b, this.radius, this.color, {this.anchor});
  final _V a, b;
  /// Shaft pieces are sorted with the feather strip they run through (they poke out both sides in 3D).
  final List<_V>? anchor;
  final double radius; // world units (tube radius)
  final Color color;
}

/// Procedural geometry — identical dimensions to prototype/assets/js/shuttle3d.js `buildShuttle`.
class _ShuttleScene {
  _ShuttleScene() {
    const seg = 40, r = .42;
    // Cork nose: lower hemisphere (SphereGeometry(.42, 40, 20, 0, 2π, π/2, π/2)), smooth normals.
    const rings = 10;
    _V s(double p, double a) => _V(r * math.sin(p) * math.cos(a), r * math.cos(p), r * math.sin(p) * math.sin(a));
    for (var i = 0; i < rings; i++) {
      final p0 = math.pi / 2 + i * (math.pi / 2) / rings, p1 = math.pi / 2 + (i + 1) * (math.pi / 2) / rings;
      for (var j = 0; j < seg; j++) {
        final a0 = j * 2 * math.pi / seg, a1 = (j + 1) * 2 * math.pi / seg;
        final pts = [s(p0, a0), s(p0, a1), s(p1, a1), s(p1, a0)];
        faces.add(_Face(pts, _Mat.cork, s((p0 + p1) / 2, (a0 + a1) / 2).norm()));
      }
    }
    // Open cylinders: cork base (y 0 → .22) and the blue leather band (r .43, y .12 → .22).
    void tube(double y0, double y1, double rr, _Mat m) {
      for (var j = 0; j < seg; j++) {
        final a0 = j * 2 * math.pi / seg, a1 = (j + 1) * 2 * math.pi / seg, am = (a0 + a1) / 2;
        faces.add(_Face([
          _V(rr * math.cos(a0), y0, rr * math.sin(a0)),
          _V(rr * math.cos(a1), y0, rr * math.sin(a1)),
          _V(rr * math.cos(a1), y1, rr * math.sin(a1)),
          _V(rr * math.cos(a0), y1, rr * math.sin(a0)),
        ], m, _V(math.cos(am), 0, math.sin(am))));
      }
    }

    tube(0, .22, r, _Mat.cork);
    tube(.12, .22, r + .01, _Mat.band);
    faces.add(_Face([for (var j = seg - 1; j >= 0; j--) _V(r * math.cos(j * 2 * math.pi / seg), .22, r * math.sin(j * 2 * math.pi / seg))], _Mat.corkCap, const _V(0, 1, 0)));

    // Feather skirt: 16 vanes. Vane outline = the THREE.Shape from the prototype, sampled into horizontal strips
    // (better depth sorting), placed with pivot.rotation.y = a → arm (0,.2,rBase) rotation.x = tilt → vane rotation.y = .18.
    const n = 16, rBase = .36, rTop = 1.0, h = 1.55;
    final tilt = math.atan2(rTop - rBase, h);
    final edge = <Offset>[
      for (var k = 0; k <= 9; k++) _bezier(const Offset(.035, 0), const Offset(.12, .55), const Offset(.2, 1.05), const Offset(.2, 1.38), k / 9),
      for (var k = 1; k <= 4; k++) _quad(const Offset(.2, 1.38), const Offset(.1, 1.5), const Offset(0, 1.6), k / 4),
    ];
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      _V place(double x, double y) => _V(x, y, 0).ry(.18).rx(tilt) + const _V(0, .2, rBase);
      _V world(_V v) => v.ry(a);
      final normal = world(const _V(0, 0, 1).ry(.18).rx(tilt));
      // Shaft: CylinderGeometry(.012, .018, 1.62) along the vane centre line (x = 0, so the .18 twist keeps it in place).
      for (var k = 0; k < edge.length - 1; k++) {
        final e0 = edge[k], e1 = edge[k + 1];
        final strip = [
          world(place(-e0.dx, e0.dy)),
          world(place(e0.dx, e0.dy)),
          world(place(e1.dx, e1.dy)),
          world(place(-e1.dx, e1.dy)),
        ];
        faces.add(_Face(strip, _Mat.feather, normal, twoSided: true));
        final y1 = math.min(e1.dy, 1.62);
        if (e0.dy < 1.62) {
          segs.add(_Seg(world(place(0, e0.dy)), world(place(0, y1)), .018 - .006 * e0.dy / 1.62, const Color(0xFFDEDBD2), anchor: strip));
        }
      }
    }
    // Two lime thread rings (TorusGeometry tube .018) binding the shafts.
    for (final d in [.55, .85]) {
      final y = .2 + d * math.cos(tilt), rr = rBase + d * math.sin(tilt) + .01;
      _V p(int j) => _V(rr * math.cos(j * 2 * math.pi / 64), y, rr * math.sin(j * 2 * math.pi / 64));
      for (var j = 0; j < 64; j++) {
        segs.add(_Seg(p(j), p(j + 1), .018, AppColors.lime400));
      }
    }
  }

  final faces = <_Face>[];
  final segs = <_Seg>[];

  /// Speed-trail points (hero): 80 points in x ±3, y ±2, z -1…-4 (deterministic).
  static final trail = List.generate(80, (i) {
    final r = math.Random(i * 7919 + 13);
    return _V((r.nextDouble() - .5) * 6, (r.nextDouble() - .5) * 4, -1 - r.nextDouble() * 3);
  });

  static Offset _bezier(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final u = 1 - t;
    return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t);
  }

  static Offset _quad(Offset p0, Offset c, Offset p1, double t) {
    final u = 1 - t;
    return p0 * (u * u) + c * (2 * u * t) + p1 * (t * t);
  }
}

class _ShuttlePainter extends CustomPainter {
  _ShuttlePainter({required this.scene, required this.pose, required this.particles, required this.time});
  final _ShuttleScene scene;
  final _Pose pose;
  final List<_V> particles;
  final double time;

  // Lights exactly as the prototype scene (three r128, legacy lights: diffuse = albedo × Σ irradiance).
  static const _sky = _V(0xDF / 255, 0xE8 / 255, 1); // HemisphereLight(0xdfe8ff, 0x0b1026, .9)
  static const _ground = _V(0x0B / 255, 0x10 / 255, 0x26 / 255);
  static const _hemiI = .9;
  static final _keyDir = const _V(3, 4, 5).norm(); // DirectionalLight(0xffffff, 1.1) at (3,4,5)
  static const _keyI = 1.1;
  static const _limePos = _V(-3, 1.5, -2), _limeCol = _V(0xD4 / 255, 1, 0x3A / 255), _limeI = 1.4; // PointLight(0xd4ff3a, 1.4, 12)
  static const _bluePos = _V(3, -2, 1), _blueCol = _V(0x1E / 255, 0x5B / 255, 1), _blueI = 1.6; // PointLight(0x1e5bff, 1.6, 12)

  static _V _albedo(_Mat m) => switch (m) {
        _Mat.cork => const _V(0xFA / 255, 0xF7 / 255, 0xF0 / 255),
        _Mat.corkCap => const _V(0xE9 / 255, 0xE4 / 255, 0xD8 / 255),
        _Mat.band => const _V(0x1E / 255, 0x5B / 255, 1),
        _Mat.feather => const _V(1, 1, 1),
        _Mat.ring => const _V(0xD4 / 255, 1, 0x3A / 255),
        _Mat.shaft => const _V(0xDE / 255, 0xDB / 255, 0xD2 / 255),
      };

  // Model → world: inner group y -.55, then wrap scale, Euler XYZ (applied Z, Y, X), then position.
  _V _xf(_V p) => (_V(p.x, p.y - .55, p.z) * pose.scale).rz(pose.roll).ry(pose.yaw).rx(pose.pitch) + _V(pose.tx, pose.ty, pose.tz);
  _V _xn(_V n) => n.rz(pose.roll).ry(pose.yaw).rx(pose.pitch);

  static double _srgb(double c) {
    c = c.clamp(0.0, 1.0);
    return c <= .0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - .055;
  }

  Color _shade(_Mat m, _V n, _V p, _V view) {
    final a = _albedo(m);
    // Hemisphere
    final hk = n.y * .5 + .5;
    var ir = (_ground * (1 - hk) + _sky * hk) * _hemiI;
    // Key (directional)
    ir = ir + const _V(1, 1, 1) * (_keyI * math.max(0.0, n.dot(_keyDir)));
    // Point lights, distance 12, decay 1
    for (final (pos, col, inten) in [(_limePos, _limeCol, _limeI), (_bluePos, _blueCol, _blueI)]) {
      final d = pos - p;
      final att = (1 - d.length / 12).clamp(0.0, 1.0);
      ir = ir + col * (inten * att * math.max(0.0, n.dot(d.norm())));
    }
    final diffuse = m == _Mat.band ? .8 : 1.0; // metalness .2 removes 20% diffuse
    final em = m == _Mat.ring ? .25 : 0.0; // thread emissiveIntensity .25
    // Exposure: keeps lit faces off pure white (the prototype's white never clips across the whole skirt).
    final ex = (m == _Mat.feather || m == _Mat.cork || m == _Mat.corkCap) ? .8 : 1.0;
    // Feather opacity .94 → pre-blend 6% of the stage colour (opaque fill = no seams between strips).
    final see = m == _Mat.feather ? .06 : 0.0;
    var r = a.x * (ir.x * diffuse * ex + em), g = a.y * (ir.y * diffuse * ex + em), b = a.z * (ir.z * diffuse * ex + em);
    // Specular (GGX approximated with Blinn-Phong) — cork roughness .55, band roughness .35 / metalness .2.
    final spec = switch (m) { _Mat.cork => .10, _Mat.band => .35, _ => 0.0 };
    if (spec > 0) {
      final hv = (_keyDir + view).norm();
      final sp = spec * math.pow(math.max(0.0, n.dot(hv)), m == _Mat.band ? 48 : 18).toDouble() * _keyI;
      r += sp;
      g += sp;
      b += sp;
    }
    const stage = Color(0xFF14225A);
    return Color.from(
      alpha: 1,
      red: _srgb(r) * (1 - see) + stage.r * see,
      green: _srgb(g) * (1 - see) + stage.g * see,
      blue: _srgb(b) * (1 - see) + stage.b * see,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final f = (size.height / 2) / math.tan(pose.fov * math.pi / 360); // vertical FOV like PerspectiveCamera
    final cam = _V(0, .2, pose.camera);
    Offset project(_V v) {
      final k = f / (pose.camera - v.z);
      return Offset(size.width / 2 + v.x * k, size.height / 2 - (v.y - .2) * k);
    }

    // Speed trail (THREE.Points, square sprites, size .035 with attenuation, opacity .7)
    if (particles.isNotEmpty) {
      final pp = Paint()..color = AppColors.lime400.withValues(alpha: .7);
      final rot = time * .03, dx = math.sin(time * .4) * .2;
      for (final p in particles) {
        final w = p.rz(rot) + _V(dx, 0, 0);
        final o = project(w);
        final s = math.max(1.2, .035 * f / (pose.camera - w.z));
        canvas.drawRect(Rect.fromCenter(center: o, width: s, height: s), pp);
      }
    }

    final items = <(double, void Function())>[];
    final fill = Paint()..isAntiAlias = true;
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    for (final face in scene.faces) {
      final w = face.pts.map(_xf).toList();
      final centre = w.fold<_V>(const _V(0, 0, 0), (a, b) => a + b) * (1 / w.length);
      final view = (cam - centre).norm();
      var n = _xn(face.normal);
      var geo = (w[1] - w[0]).cross(w[2] - w[0]);
      if (geo.length < 1e-9 && w.length > 3) geo = (w[2] - w[0]).cross(w[3] - w[0]);
      if (geo.dot(n) < 0) geo = geo * -1; // orient geometric normal with the shading normal
      if (geo.dot(view) < 0) {
        if (!face.twoSided) continue; // FrontSide culling
        n = n * -1; // DoubleSide: back face uses the flipped normal
      }
      final col = _shade(face.mat, n, centre, view);
      final path = Path()..addPolygon(w.map(project).toList(), true);
      items.add((centre.z + (face.mat == _Mat.band ? .06 : 0), () {
        canvas.drawPath(path, fill..color = col);
        canvas.drawPath(path, seam..color = col); // hide AA seams between adjacent polygons
      }));
    }
    for (final s in scene.segs) {
      final a = _xf(s.a), b = _xf(s.b);
      final mid = (a + b) * .5;
      final k = f / (pose.camera - mid.z);
      final isRing = s.color == AppColors.lime400;
      final paint = Paint()
        ..strokeWidth = math.max(1, s.radius * 2 * k * pose.scale)
        ..strokeCap = StrokeCap.round
        ..color = _shade(isRing ? _Mat.ring : _Mat.shaft, (cam - mid).norm(), mid, (cam - mid).norm());
      final pa = project(a), pb = project(b);
      final anc = s.anchor;
      final depth = anc == null ? mid.z : anc.map(_xf).fold<double>(0, (z, v) => z + v.z) / anc.length;
      items.add((depth + (isRing ? .12 : .0005), () => canvas.drawLine(pa, pb, paint)));
    }
    items.sort((x, y) => x.$1.compareTo(y.$1));
    for (final (_, draw) in items) {
      draw();
    }
  }

  @override
  bool shouldRepaint(_ShuttlePainter old) => true;
}
