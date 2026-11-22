// Top-down badminton court (CustomPainter) for the live scorer: light surface, ink lines, bold net,
// players that glide between service courts, highlighted serve / receive boxes and a shuttle that flies
// along a parabola (seen from above: lift + scale + shadow) every time a point is scored.
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../domain/scoring_engine.dart';
import '../../../../l10n/l10n.dart';

/// What the court shows (derived from the engine after each landed rally).
class CourtView {
  const CourtView({
    required this.teamA,
    required this.teamB,
    required this.rightA,
    required this.rightB,
    required this.server,
    required this.box,
    required this.serverIndex,
    required this.aOnLeft,
    required this.done,
  });
  final List<String> teamA;
  final List<String> teamB;
  final int rightA, rightB;
  final Team server;
  final ServeBox box;
  final int serverIndex;
  final bool aOnLeft;
  final bool done;
}

// Court units (viewBox -60 -60 1460 730, court 1340 × 610).
const _vbX = -60.0, _vbY = -60.0, _vbW = 1460.0, _vbH = 730.0;
const _spotLeft = {ServeBox.right: Offset(262, 457), ServeBox.left: Offset(262, 152)};
const _spotRight = {ServeBox.right: Offset(1078, 152), ServeBox.left: Offset(1078, 457)};
const _boxLeft = {ServeBox.right: Offset(76, 305), ServeBox.left: Offset(76, 0)};
const _boxRight = {ServeBox.right: Offset(868, 0), ServeBox.left: Offset(868, 305)};

class LiveCourt extends StatefulWidget {
  const LiveCourt({super.key, required this.view});
  final CourtView view;

  @override
  State<LiveCourt> createState() => LiveCourtState();
}

class LiveCourtState extends State<LiveCourt> with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), value: 1);
  late final AnimationController _fly = AnimationController(vsync: this);
  late final AnimationController _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  final _rnd = math.Random();

  Map<String, Offset> _from = {}, _to = {};
  Offset _flyFrom = Offset.zero, _flyTo = Offset.zero, _rippleAt = Offset.zero;
  double _flyH = 180;
  bool _flying = false;
  Completer<void>? _flight;

  bool _isLeft(Team t, CourtView v) => (t == Team.a) == v.aOnLeft;

  Offset _spot(Team t, ServeBox side, CourtView v) => (_isLeft(t, v) ? _spotLeft : _spotRight)[side]!;

  Map<String, Offset> _targets(CourtView v) {
    final m = <String, Offset>{};
    for (final t in Team.values) {
      final ids = t == Team.a ? v.teamA : v.teamB;
      final r = t == Team.a ? v.rightA : v.rightB;
      for (var k = 0; k < ids.length; k++) {
        m[ids[k]] = _spot(t, r == k ? ServeBox.right : ServeBox.left, v);
      }
    }
    final srvLeft = _isLeft(v.server, v);
    m['#srv'] = (srvLeft ? _boxLeft : _boxRight)[v.box]!;
    m['#rcv'] = (srvLeft ? _boxRight : _boxLeft)[v.box]!;
    return m;
  }

  Map<String, Offset> _current() {
    final t = AppMotion.spring.transform(_move.value);
    return {for (final k in _to.keys) k: Offset.lerp(_from[k] ?? _to[k], _to[k], t)!};
  }

  @override
  void initState() {
    super.initState();
    _to = _targets(widget.view);
    _from = Map.of(_to);
    _fly.addStatusListener((s) {
      if (s == AnimationStatus.completed) _land();
    });
  }

  @override
  void didUpdateWidget(LiveCourt oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _targets(widget.view);
    if (!_mapEq(next, _to)) {
      _from = _current();
      _to = next;
      _move.forward(from: 0);
    }
  }

  bool _mapEq(Map<String, Offset> a, Map<String, Offset> b) => a.length == b.length && a.keys.every((k) => a[k] == b[k]);

  @override
  void dispose() {
    _move.dispose();
    _fly.dispose();
    _ripple.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _land() {
    _flying = false;
    _rippleAt = _flyTo;
    _ripple.forward(from: 0);
    final c = _flight;
    _flight = null;
    c?.complete();
  }

  /// Instantly finish an in-flight shuttle (used when the scorer taps again quickly or undoes).
  void finishFlight() {
    if (!_flying) return;
    _fly.stop();
    _land();
  }

  /// Fly the shuttle from a [winner] player (from the pre-rally [view]) to a random spot on the other half.
  Future<void> fly(Team winner, CourtView view, {Duration duration = const Duration(milliseconds: 640)}) {
    finishFlight();
    final ids = winner == Team.a ? view.teamA : view.teamB;
    final r = winner == Team.a ? view.rightA : view.rightB;
    final k = _rnd.nextBool() ? 0 : 1;
    _flyFrom = _spot(winner, r == k ? ServeBox.right : ServeBox.left, view);
    final targetLeft = !_isLeft(winner, view);
    _flyTo = Offset((targetLeft ? 60 : 900) + _rnd.nextDouble() * 380, 50 + _rnd.nextDouble() * 510);
    _flyH = 150 + _rnd.nextDouble() * 90;
    assert(ids.isNotEmpty);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final c = Completer<void>();
    _flight = c;
    if (reduce || duration == Duration.zero) {
      _land();
      return c.future;
    }
    _flying = true;
    _fly.duration = duration;
    _fly.forward(from: 0);
    return c.future;
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: context.l10n.matchCourtSemantics,
        child: AspectRatio(
          aspectRatio: _vbW / _vbH,
          child: AnimatedBuilder(
            animation: Listenable.merge([_move, _fly, _ripple, _glow]),
            builder: (_, _) => CustomPaint(
              painter: _CourtPainter(
                view: widget.view,
                pos: _current(),
                glow: _glow.value,
                flying: _flying,
                flyT: _fly.value,
                flyFrom: _flyFrom,
                flyTo: _flyTo,
                flyH: _flyH,
                ripple: _ripple.isAnimating ? _ripple.value : null,
                rippleAt: _rippleAt,
                isLeft: (t) => _isLeft(t, widget.view),
                labelA: context.l10n.matchTeamUpper(Team.a.label),
                labelB: context.l10n.matchTeamUpper(Team.b.label),
              ),
            ),
          ),
        ),
      );
}

class _CourtPainter extends CustomPainter {
  _CourtPainter({
    required this.view,
    required this.pos,
    required this.glow,
    required this.flying,
    required this.flyT,
    required this.flyFrom,
    required this.flyTo,
    required this.flyH,
    required this.ripple,
    required this.rippleAt,
    required this.isLeft,
    required this.labelA,
    required this.labelB,
  });
  final String labelA, labelB;
  final CourtView view;
  final Map<String, Offset> pos;
  final double glow;
  final bool flying;
  final double flyT;
  final Offset flyFrom, flyTo;
  final double flyH;
  final double? ripple;
  final Offset rippleAt;
  final bool Function(Team) isLeft;

  static const _ink = AppColors.ink900;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / _vbW;
    canvas.save();
    canvas.scale(s);
    canvas.translate(-_vbX, -_vbY);

    canvas.drawRect(const Rect.fromLTWH(_vbX, _vbY, _vbW, _vbH), Paint()..color = const Color(0xFFF1F8F2));
    const court = Rect.fromLTWH(0, 0, 1340, 610);
    canvas.drawRect(
      court,
      Paint()..shader = const LinearGradient(colors: [Color(0xFFE3F2E6), Color(0xFFD3EBD9)], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(court),
    );

    // Serve / receive boxes.
    if (!view.done) {
      final srv = pos['#srv']!, rcv = pos['#rcv']!;
      final srvRect = srv & const Size(396, 305);
      canvas.drawRect(srvRect, Paint()..color = AppColors.court600.withValues(alpha: .08 + .14 * (1 - glow * .45)));
      canvas.drawRect(srvRect.deflate(3.5), Paint()
        ..color = AppColors.court600
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7);
      final rcvRect = (rcv & const Size(396, 305)).deflate(3);
      canvas.drawRect(rcvRect, Paint()..color = _ink.withValues(alpha: .04));
      _dashedRect(canvas, rcvRect, Paint()
        ..color = _ink.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5);
    }

    // Lines.
    final line = Paint()
      ..color = _ink.withValues(alpha: .42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawRect(court, line);
    for (final y in [46.0, 564.0]) {
      canvas.drawLine(Offset(0, y), Offset(1340, y), line);
    }
    for (final x in [472.0, 868.0, 76.0, 1264.0]) {
      canvas.drawLine(Offset(x, 0), Offset(x, 610), line);
    }
    canvas.drawLine(const Offset(0, 305), const Offset(472, 305), line);
    canvas.drawLine(const Offset(868, 305), const Offset(1340, 305), line);

    // Net.
    canvas.drawLine(const Offset(670, -30), const Offset(670, 640), Paint()
      ..color = _ink
      ..strokeWidth = 12);
    final dash = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    for (var y = -30.0; y < 640; y += 18) {
      canvas.drawLine(Offset(670, y), Offset(670, math.min(y + 8, 640)), dash);
    }
    canvas.drawCircle(const Offset(670, -30), 14, Paint()..color = _ink);
    canvas.drawCircle(const Offset(670, 640), 14, Paint()..color = _ink);

    // Team labels follow the ends.
    _text(canvas, labelA, Offset(isLeft(Team.a) ? 236 : 1104, -52), AppColors.court600);
    _text(canvas, labelB, Offset(isLeft(Team.b) ? 236 : 1104, -52), _ink);

    // Players.
    final serverId = view.done ? null : (view.server == Team.a ? view.teamA : view.teamB)[view.serverIndex];
    for (final t in Team.values) {
      for (final id in t == Team.a ? view.teamA : view.teamB) {
        final p = pos[id];
        if (p == null) continue;
        if (id == serverId) {
          canvas.drawCircle(p, 68, Paint()..color = AppColors.lime400.withValues(alpha: .55));
          canvas.drawCircle(p, 68, Paint()
            ..color = AppColors.court600
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8);
        }
        canvas.drawCircle(p, 52, Paint()..color = t == Team.a ? AppColors.court600 : _ink);
        canvas.drawCircle(p, 52, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7);
        _text(canvas, id, p.translate(0, -26), Colors.white, num: true);
      }
    }

    // Landing ripple.
    if (ripple != null) {
      final r = AppMotion.easeOut.transform(ripple!);
      canvas.drawCircle(rippleAt, 10 + 100 * r, Paint()
        ..color = AppColors.court600.withValues(alpha: 1 - r)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6);
    }

    // Shuttle.
    if (flying) {
      final p = flyT;
      final x = flyFrom.dx + (flyTo.dx - flyFrom.dx) * p;
      final gy = flyFrom.dy + (flyTo.dy - flyFrom.dy) * p;
      final lift = flyH * 4 * p * (1 - p);
      final dx = flyTo.dx - flyFrom.dx, dy = (flyTo.dy - flyFrom.dy) - flyH * 4 * (1 - 2 * p);
      final arc = math.sin(math.pi * p);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, gy + 8), width: 68 * (1 - .35 * arc), height: 28 * (1 - .35 * arc)),
        Paint()..color = _ink.withValues(alpha: .38 - .22 * arc),
      );
      _shuttle(canvas, Offset(x, gy - lift), math.atan2(dy, dx), .85 + .6 * arc);
    } else if (serverId != null) {
      final sp = pos[serverId]!;
      final left = isLeft(view.server);
      _shuttle(canvas, sp.translate(left ? 70 : -70, -48), (left ? -30 : 210) * math.pi / 180, .9);
    }
    canvas.restore();
  }

  void _shuttle(Canvas c, Offset at, double angle, double scale) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    c.scale(scale);
    // Skirt (feathers) behind the cork, pointing away from the flight direction.
    final skirt = Path()
      ..moveTo(10, -10)
      ..lineTo(-34, -24)
      ..quadraticBezierTo(-40, 0, -34, 24)
      ..lineTo(10, 10)
      ..close();
    c.drawPath(skirt, Paint()..color = Colors.white);
    c.drawPath(skirt, Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round);
    c.drawLine(const Offset(-30, -12), const Offset(6, -4), Paint()
      ..color = AppColors.court600
      ..strokeWidth = 3);
    c.drawLine(const Offset(-30, 12), const Offset(6, 4), Paint()
      ..color = AppColors.court600
      ..strokeWidth = 3);
    c.drawCircle(const Offset(20, 0), 13, Paint()..color = AppColors.lime400);
    c.drawCircle(const Offset(20, 0), 13, Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    c.restore();
  }

  void _dashedRect(Canvas c, Rect r, Paint p) {
    void dashLine(Offset a, Offset b) {
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += 32) {
        c.drawLine(a + dir * d, a + dir * math.min(d + 18, len), p);
      }
    }

    dashLine(r.topLeft, r.topRight);
    dashLine(r.topRight, r.bottomRight);
    dashLine(r.bottomRight, r.bottomLeft);
    dashLine(r.bottomLeft, r.topLeft);
  }

  void _text(Canvas c, String text, Offset center, Color color, {bool num = false}) {
    final style = num
        ? AppText.num(42, color: color)
        : AppText.label.copyWith(fontSize: 34, fontWeight: FontWeight.w800, color: color, letterSpacing: 3);
    final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, Offset(center.dx - tp.width / 2, center.dy));
  }

  @override
  bool shouldRepaint(_CourtPainter old) => true;
}
