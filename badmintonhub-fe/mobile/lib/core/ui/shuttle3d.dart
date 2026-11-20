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
  final _particles = List.generate(80, (i) {
    final r = math.Random(i * 7919);
    return Offset(r.nextDouble() * 2 - 1, r.nextDouble() * 2 - 1);
  });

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
    Widget paint = CustomPaint(
      size: Size.infinite,
      painter: _ShuttlePainter(scene: _scene, pose: pose, particles: hero ? _particles : const [], time: _t),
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
  _V norm() {
    final l = math.sqrt(x * x + y * y + z * z);
    return l == 0 ? this : _V(x / l, y / l, z / l);
  }
}

enum _Mat { cork, corkCap, band, feather, ring }

class _Face {
  _Face(this.pts, this.mat, {this.twoSided = false});
  final List<_V> pts;
  final _Mat mat;
  final bool twoSided;
}

/// Procedural geometry (units match the Three.js version: cork at bottom, skirt opening upward).
class _ShuttleScene {
  _ShuttleScene() {
    const seg = 28;
    // Cork hemisphere (nose pointing down, centre at y=0) + cylinder + blue band + top cap.
    const r = .42;
    for (var i = 0; i < 6; i++) {
      final p0 = math.pi / 2 + i * (math.pi / 2) / 6, p1 = math.pi / 2 + (i + 1) * (math.pi / 2) / 6;
      for (var j = 0; j < seg; j++) {
        final a0 = j * 2 * math.pi / seg, a1 = (j + 1) * 2 * math.pi / seg;
        _V s(double p, double a) => _V(r * math.sin(p) * math.cos(a), r * math.cos(p), r * math.sin(p) * math.sin(a));
        faces.add(_Face([s(p0, a0), s(p0, a1), s(p1, a1), s(p1, a0)], _Mat.cork));
      }
    }
    void ring(double y0, double y1, double rr, _Mat m) {
      for (var j = 0; j < seg; j++) {
        final a0 = j * 2 * math.pi / seg, a1 = (j + 1) * 2 * math.pi / seg;
        faces.add(_Face([
          _V(rr * math.cos(a0), y0, rr * math.sin(a0)),
          _V(rr * math.cos(a1), y0, rr * math.sin(a1)),
          _V(rr * math.cos(a1), y1, rr * math.sin(a1)),
          _V(rr * math.cos(a0), y1, rr * math.sin(a0)),
        ], m, twoSided: true));
      }
    }
    ring(0, .12, r, _Mat.cork);
    ring(.12, .22, r + .01, _Mat.band);
    faces.add(_Face([for (var j = 0; j < seg; j++) _V(r * math.cos(j * 2 * math.pi / seg), .22, r * math.sin(j * 2 * math.pi / seg))], _Mat.corkCap, twoSided: true));
    // 16 feather vanes on a cone (base r .36 at y .2 → top r 1.0 at y 1.75), slightly twisted to overlap.
    const n = 16, rb = .36, rt = 1.0, yb = .2, yt = 1.75;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      final tan = _V(-math.sin(a), 0, math.cos(a));
      final bc = _V(rb * math.cos(a), yb, rb * math.sin(a));
      final tc = _V(rt * math.cos(a), yt, rt * math.sin(a));
      final mid = bc + (tc - bc) * .78;
      final midTan = tan * .19;
      final tip = tc + _V(math.cos(a) * .05, .09, math.sin(a) * .05);
      faces.add(_Face([
        bc - tan * .035,
        bc + tan * .035,
        mid + midTan,
        tc + tan * .2,
        tip,
        tc - tan * .2,
        mid - midTan,
      ], _Mat.feather, twoSided: true));
      shafts.add((bc, tc));
    }
    // Lime thread rings binding the shafts.
    for (final f in [.55 / 1.62, .85 / 1.62]) {
      final y = yb + (yt - yb) * f, rr = rb + (rt - rb) * f + .012;
      threadRings.add([for (var j = 0; j <= 40; j++) _V(rr * math.cos(j * 2 * math.pi / 40), y, rr * math.sin(j * 2 * math.pi / 40))]);
    }
  }
  final faces = <_Face>[];
  final shafts = <(_V, _V)>[];
  final threadRings = <List<_V>>[];
}

class _ShuttlePainter extends CustomPainter {
  _ShuttlePainter({required this.scene, required this.pose, required this.particles, required this.time});
  final _ShuttleScene scene;
  final _Pose pose;
  final List<Offset> particles;
  final double time;

  static const _light = _V(.45, .6, .66); // key light direction (towards viewer, up-right)

  _V _xf(_V p) {
    // centre the model (y -0.55), scale, yaw (Y), pitch (X), roll (Z), translate
    var v = _V(p.x, p.y - .55, p.z) * (pose.scale * .8);
    final cy = math.cos(pose.yaw), sy = math.sin(pose.yaw);
    v = _V(v.x * cy + v.z * sy, v.y, -v.x * sy + v.z * cy);
    final cx = math.cos(pose.pitch), sx = math.sin(pose.pitch);
    v = _V(v.x, v.y * cx - v.z * sx, v.y * sx + v.z * cx);
    final cz = math.cos(pose.roll), sz = math.sin(pose.roll);
    v = _V(v.x * cz - v.y * sz, v.x * sz + v.y * cz, v.z);
    return v + _V(pose.tx, pose.ty, pose.tz);
  }

  Offset _project(_V v, Size size, double f) {
    final d = pose.camera - v.z; // camera at +z looking toward -z
    final k = f / d;
    return Offset(size.width / 2 + v.x * k, size.height / 2 - (v.y - .2) * k);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final f = (size.height / 2) / math.tan(pose.fov * math.pi / 360);
    // glow behind
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, size.shortestSide * .42,
        Paint()..shader = RadialGradient(colors: [AppColors.court600.withValues(alpha: .22), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: size.shortestSide * .42)));
    // speed particles (hero)
    if (particles.isNotEmpty) {
      final pp = Paint()..color = AppColors.lime400.withValues(alpha: .7);
      for (var i = 0; i < particles.length; i++) {
        final p = particles[i];
        final ang = time * .03;
        final x = p.dx * math.cos(ang) - p.dy * math.sin(ang) + math.sin(time * .4) * .07;
        final y = p.dx * math.sin(ang) + p.dy * math.cos(ang);
        canvas.drawCircle(Offset(c.dx + x * size.width * .5, c.dy + y * size.height * .45), 1.1 + (i % 3) * .4, pp);
      }
    }
    // faces → transform, cull, shade, sort
    final drawList = <(double, Path, Color, bool)>[];
    for (final face in scene.faces) {
      final w = face.pts.map(_xf).toList();
      var n = (w[1] - w[0]).cross(w[2] - w[0]).norm();
      final centre = w.fold<_V>(const _V(0, 0, 0), (a, b) => a + b) * (1 / w.length);
      final toCam = (_V(0, .2, pose.camera) - centre).norm();
      var facing = n.dot(toCam);
      if (facing < 0) {
        if (!face.twoSided) continue;
        n = n * -1;
        facing = -facing;
      }
      final lambert = math.max(0.0, n.dot(_light.norm()));
      final rim = math.pow(1 - facing, 2).toDouble() * .35;
      final base = switch (face.mat) {
        _Mat.cork => const Color(0xFFFAF7F0),
        _Mat.corkCap => const Color(0xFFE9E4D8),
        _Mat.band => AppColors.court600,
        _Mat.feather => const Color(0xFFFFFFFF),
        _Mat.ring => AppColors.lime400,
      };
      final k = face.mat == _Mat.feather ? .78 + .3 * lambert : .62 + .45 * lambert;
      var col = Color.from(alpha: face.mat == _Mat.feather ? .94 : 1, red: (base.r * k).clamp(0, 1), green: (base.g * k).clamp(0, 1), blue: (base.b * k).clamp(0, 1));
      if (face.mat == _Mat.feather && rim > 0) col = Color.lerp(col, const Color(0xFFD4FF3A), rim * .5)!;
      final path = Path()..addPolygon(w.map((v) => _project(v, size, f)).toList(), true);
      drawList.add((centre.z, path, col, face.mat == _Mat.feather));
    }
    drawList.sort((a, b) => a.$1.compareTo(b.$1));
    final fill = Paint()..isAntiAlias = true;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = const Color(0x22000000);
    for (final (_, path, col, feather) in drawList) {
      canvas.drawPath(path, fill..color = col);
      if (feather) canvas.drawPath(path, edge);
    }
    // shafts
    final shaft = Paint()
      ..color = const Color(0xFFD8D4CA)
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (final (a, b) in scene.shafts) {
      canvas.drawLine(_project(_xf(a), size, f), _project(_xf(b), size, f), shaft);
    }
    // lime thread rings (with glow)
    for (final ring in scene.threadRings) {
      final path = Path()..addPolygon(ring.map((v) => _project(_xf(v), size, f)).toList(), false);
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = AppColors.lime400.withValues(alpha: .25));
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = AppColors.lime400);
    }
  }

  @override
  bool shouldRepaint(_ShuttlePainter old) => true;
}
