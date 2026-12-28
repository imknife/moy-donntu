import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../domain/season.dart';
import 'art.dart';
import 'awake.dart';
import 'settings_group.dart';
import 'theme.dart';

const _fall = Duration(seconds: 24);
const skyPasses = 1;
const double _travel = 260;
const double skyDepth = 210;
const double garlandRoom = 14;

class _Speck {
  _Speck(Random r, int i)
      : x = r.nextDouble(),
        y = r.nextDouble(),
        size = 0.6 + r.nextDouble() * 0.7,
        speed = 0.55 + r.nextDouble() * 0.75,
        sway = 5 + r.nextDouble() * 11,
        phase = r.nextDouble() * 2 * pi,
        big = i % 6 == 0;
  final double x, y, size, speed, sway, phase;
  final bool big;
}

List<_Speck> _makeSpecks(int seed, int count) {
  final r = Random(seed);
  return [for (var i = 0; i < count; i++) _Speck(r, i)];
}

double _glide(double t) {
  const a = 0.08, b = 0.2;
  final top = 1 / (1 - a / 2 - b / 2);
  if (t < a) return top * t * t / (2 * a);
  if (t < 1 - b) return top * (a / 2 + (t - a));
  final left = 1 - t;
  return 1 - top * left * left / (2 * b);
}

class SeasonSky extends StatefulWidget {
  const SeasonSky({super.key, required this.shift, this.shown, this.garland = true, this.depth = skyDepth, this.ground = 0});
  final ValueListenable<double> shift;
  final ValueListenable<bool>? shown;
  final bool garland;
  final double depth;
  final double ground;

  @override
  State<SeasonSky> createState() => _SeasonSkyState();
}

class _SeasonSkyState extends State<SeasonSky> with SingleTickerProviderStateMixin, Awake {
  late final AnimationController _drift;
  double _base = 0;
  int _left = skyPasses;
  bool _seen = false;

  @override
  bool get wanted => _left > 0 && (widget.shown?.value ?? true) && widget.shift.value < widget.depth;

  @override
  void initState() {
    super.initState();
    _drift = AnimationController(vsync: this, duration: _fall)..addStatusListener(_finished);
    _seen = widget.shown?.value ?? true;
    widget.shown?.addListener(_shownChanged);
    widget.shift.addListener(reviewAwake);
  }

  void _shownChanged() {
    final seen = widget.shown!.value;
    if (seen && !_seen) _left = skyPasses;
    _seen = seen;
    reviewAwake();
  }

  @override
  void didUpdateWidget(SeasonSky old) {
    super.didUpdateWidget(old);
    if (old.shown != widget.shown) {
      old.shown?.removeListener(_shownChanged);
      widget.shown?.addListener(_shownChanged);
    }
    if (old.shift != widget.shift) {
      old.shift.removeListener(reviewAwake);
      widget.shift.addListener(reviewAwake);
    }
  }

  @override
  void dispose() {
    widget.shown?.removeListener(_shownChanged);
    widget.shift.removeListener(reviewAwake);
    _drift.dispose();
    super.dispose();
  }

  @override
  void awakeChanged() {
    if (awake) {
      _drift.forward(from: _drift.value);
    } else {
      _drift.stop();
    }
  }

  void _finished(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _base += _travel;
    _drift.value = 0;
    _left--;
    if (_left > 0 && awake) {
      _drift.forward(from: 0);
    } else {
      reviewAwake();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    if (c.season == Season.none) return const SizedBox.shrink();
    final top = MediaQuery.paddingOf(context).top;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SkyPainter(pal: c, drift: _drift, shift: widget.shift, base: () => _base, top: top, garland: widget.garland && c.season == Season.newYear, depth: widget.depth + top, ground: widget.ground),
        ),
      ),
    );
  }
}

class TopVeil extends StatelessWidget {
  const TopVeil({super.key, required this.scrolled, required this.color, this.from = 28});
  final ValueListenable<double> scrolled;
  final Color color;
  final double from;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: scrolled,
          builder: (context, _) => ColoredBox(color: color.withValues(alpha: ((scrolled.value - from + 28) / 28).clamp(0.0, 1.0)), child: const SizedBox.expand()),
        ),
      );
}

double garlandSpace(BuildContext context) => context.pal.season == Season.newYear ? garlandRoom : 0;

class SeasonTab extends StatefulWidget {
  const SeasonTab({super.key, required this.tab, required this.index, required this.child});
  final ValueListenable<int> tab;
  final int index;
  final Widget child;

  @override
  State<SeasonTab> createState() => _SeasonTabState();
}

class _SeasonTabState extends State<SeasonTab> {
  final ValueNotifier<double> _scrolled = ValueNotifier(0);
  late final ValueNotifier<bool> _front = ValueNotifier(widget.tab.value == widget.index);

  @override
  void initState() {
    super.initState();
    widget.tab.addListener(_switched);
  }

  void _switched() => _front.value = widget.tab.value == widget.index;

  @override
  void dispose() {
    widget.tab.removeListener(_switched);
    _scrolled.dispose();
    _front.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        if (context.pal.season != Season.none) Positioned.fill(child: SeasonSky(shift: _scrolled, shown: _front, depth: 170)),
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n.metrics.axis == Axis.vertical) _scrolled.value = n.metrics.pixels;
              return false;
            },
            child: widget.child,
          ),
        ),
        Positioned(top: 0, left: 0, right: 0, height: MediaQuery.paddingOf(context).top, child: TopVeil(scrolled: _scrolled, color: context.pal.pageGray)),
      ]);
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.pal, required this.drift, required this.shift, required this.base, required this.top, required this.garland, required this.depth, required this.ground}) : super(repaint: Listenable.merge([drift, shift]));
  final Pal pal;
  final Animation<double> drift;
  final ValueListenable<double> shift;
  final double Function() base;
  final double top;
  final bool garland;
  final double depth;
  final double ground;

  static final _snow = _makeSpecks(7, 30);
  static final _petals = _makeSpecks(11, 12);

  @override
  void paint(Canvas canvas, Size size) {
    if (shift.value >= depth) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(0, -max(0.0, shift.value));
    final area = Rect.fromLTWH(0, 0, size.width, depth);
    canvas.drawRect(area.inflate(1), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [pal.skyTop, pal.skyTop.withValues(alpha: 0)], stops: const [0.1, 1]).createShader(area));
    final way = base() + _travel * _glide(drift.value);
    pal.season == Season.spring ? _spring(canvas, size, way) : _flakes(canvas, size, way);
    if (garland) paintGarland(canvas, size.width, top + 1, way, pal.dark);
    if (pal.season == Season.newYear || pal.season == Season.winter) {
      if (ground > 0) _paintWood(canvas, size.width, top + ground + 24, pal.dark);
    }
    canvas.restore();
  }

  double _alpha(double y) => (1 - y / depth).clamp(0.0, 1.0);

  void _flakes(Canvas canvas, Size size, double way) {
    final paint = Paint()..isAntiAlias = true;
    final span = depth + 16;
    for (final f in _snow) {
      final y = (f.y * span + way * f.speed) % span - 8;
      final x = f.x * size.width + sin(way * 0.018 + f.phase) * f.sway;
      final alpha = 0.95 * _alpha(y);
      canvas.drawCircle(Offset(x, y), (f.big ? 2.3 : 1.4) * f.size, paint..color = pal.flake.withValues(alpha: alpha * (f.big ? 0.55 : 0.8)));
    }
  }

  void _spring(Canvas canvas, Size size, double way) {
    final paint = Paint()..isAntiAlias = true;
    final span = depth + 24;
    for (final f in _petals) {
      final y = (f.y * span + way * f.speed * 0.8) % span - 12;
      final x = f.x * size.width + sin(way * 0.014 + f.phase) * f.sway * 1.8;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(f.phase + way * 0.012 * f.speed);
      canvas.scale(f.size * 1.05, f.size * (0.72 + 0.28 * cos(way * 0.03 + f.phase)));
      canvas.drawPath(shape('M0 -6 C4.4 -4 4.8 2 1.2 6 L0 4.8 L-1.2 6 C-4.8 2 -4.4 -4 0 -6 Z'), paint..color = pal.flake.withValues(alpha: 0.85 * _alpha(y)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.pal != pal || old.top != top || old.garland != garland || old.depth != depth || old.ground != ground;
}

void paintGarland(Canvas canvas, double width, double top, double way, bool dark) {
  final swags = max(2, (width / 200).round());
  final step = width / swags;
  const sag = 15.0;
  final path = Path()..moveTo(0, top);
  for (var i = 0; i < swags; i++) {
    path.quadraticBezierTo((i + 0.5) * step, top + sag * 2, (i + 1) * step, top);
  }
  canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = dark ? const Color(0xFF5E7D96) : const Color(0xFF8AA6BC));
  final glow = Paint()..isAntiAlias = true;
  final warm = dark ? const Color(0xFFFFD48A) : const Color(0xFFF2A93B);
  var n = 0;
  for (var i = 0; i < swags; i++) {
    for (var k = 0; k < 9; k++) {
      final t = (k + 0.5) / 9;
      final at = Offset((i + t) * step, top + sag * 4 * t * (1 - t) + 1.5);
      final light = 0.62 + 0.38 * sin(way * 0.02 + n * 2.1);
      canvas.drawCircle(at, 6.5, glow..color = warm.withValues(alpha: (dark ? 0.2 : 0.18) * light));
      canvas.drawCircle(at, 2.1, glow..color = Color.lerp(warm, Colors.white, (dark ? 0.35 : 0.1) * light)!);
      n++;
    }
  }
}

final _wood = [for (var i = 0, r = Random(21); i < 34; i++) (x: (i + r.nextDouble() * 0.7) / 34, high: 0.45 + r.nextDouble() * 0.55, far: i.isEven)];

void paintFir(Canvas canvas, Offset foot, double high, Paint paint) {
  final path = Path()..moveTo(foot.dx, foot.dy - high);
  const tiers = 4;
  for (var side = 1; side >= -1; side -= 2) {
    for (var k = 0; k < tiers; k++) {
      final i = side > 0 ? k + 1 : tiers - k;
      final wide = high * (0.07 + 0.062 * i) * side;
      final y = foot.dy - high * (1 - i / tiers * 0.94);
      if (side > 0) {
        path
          ..lineTo(foot.dx + wide, y)
          ..lineTo(foot.dx + wide * (i == tiers ? 0.16 : 0.46), y);
      } else {
        path
          ..lineTo(foot.dx + wide * (i == tiers ? 0.16 : 0.46), y)
          ..lineTo(foot.dx + wide, y);
      }
    }
    if (side > 0) {
      path
        ..lineTo(foot.dx + high * 0.03, foot.dy)
        ..lineTo(foot.dx - high * 0.03, foot.dy);
    }
  }
  canvas.drawPath(path..close(), paint);
}

void _paintWood(Canvas canvas, double width, double base, bool dark) {
  final paint = Paint()..isAntiAlias = true;
  for (final far in const [true, false]) {
    paint.color = dark ? (far ? const Color(0xFF2D475F) : const Color(0xFF324F69)) : (far ? const Color(0xFFC6DBEA) : const Color(0xFFB9D2E4));
    for (final f in _wood) {
      if (f.far == far) paintFir(canvas, Offset(f.x * (width + 24) - 12, base), f.high * (far ? 78 : 60) * (0.72 + 0.28 * f.x), paint);
    }
  }
}

class BarEdge extends StatelessWidget {
  const BarEdge({super.key, required this.radius});
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    if (c.season == Season.none) return const SizedBox.shrink();
    return IgnorePointer(child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _EdgePainter(c, radius))));
  }
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter(this.pal, this.radius);
  final Pal pal;
  final double radius;

  double _edge(double x, double width) {
    final near = min(x, width - x);
    if (near >= radius) return 0;
    final d = radius - near;
    return radius - sqrt(max(0, radius * radius - d * d));
  }

  @override
  void paint(Canvas canvas, Size size) => pal.season == Season.spring ? _grass(canvas, size) : _drift(canvas, size);

  void _drift(Canvas canvas, Size size) {
    const start = 11.0;
    final end = size.width - start;
    double fade(double x) => (min(x - start, end - x) / 30).clamp(0.0, 1.0);
    double high(double x) => (3.4 + 1.6 * sin(x / 47 + 1)) * sqrt(fade(x));
    double low(double x) => (2.2 + 1.5 * sin(x / 31 + 2)) * fade(x);
    final path = Path()..moveTo(start, _edge(start, size.width));
    for (var x = start; x <= end; x += 2) {
      path.lineTo(x, _edge(x, size.width) - high(x));
    }
    for (var x = end; x >= start; x -= 2) {
      path.lineTo(x, _edge(x, size.width) + low(x));
    }
    path.close();
    canvas.drawPath(path.shift(const Offset(0, 1.5)), Paint()..color = pal.snowShade.withValues(alpha: 0.55)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
    canvas.drawPath(path, Paint()..color = pal.snow);
  }

  void _grass(Canvas canvas, Size size) {
    final r = Random(5);
    final blade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.9;
    final pen = Pen(canvas);
    const greens = [Color(0xFF3E9B63), Color(0xFF5DB37C), Color(0xFF2F8557)];
    var n = 0;
    for (var x = 26.0; x < size.width - 24; x += 9 + r.nextDouble() * 9) {
      final y = _edge(x, size.width) + 1;
      final h = 5 + r.nextDouble() * 4;
      for (var i = -1; i <= 1; i++) {
        canvas.drawPath(
            Path()
              ..moveTo(x + i * 1.6, y)
              ..quadraticBezierTo(x + i * 2, y - h * 0.6, x + i * 4.2, y - h * (i == 0 ? 1.15 : 0.85)),
            blade..color = greens[(n + i + 1) % 3]);
      }
      if (n % 5 == 2) {
        canvas.drawLine(Offset(x + 6, y), Offset(x + 6, y - 7), blade..color = greens[2]);
        paintBlossom(pen, x + 6, y - 9, 2.3, n % 2 == 0 ? 0xFFF08DB2 : 0xFFFFFFFF, 0xFFFFC23D);
      }
      n++;
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) => old.pal != pal || old.radius != radius;
}
