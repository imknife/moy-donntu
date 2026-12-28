import 'dart:math';

import 'package:flutter/material.dart' hide Badge;

import '../domain/badges.dart';
import 'art.dart';
import 'theme.dart';

const _metal = {
  BadgeTier.common: (Color(0xFF7D95AB), Color(0xFF5B738A)),
  BadgeTier.rare: (Color(0xFF3F8FDB), Color(0xFF2768AD)),
  BadgeTier.epic: (Color(0xFF8A68DE), Color(0xFF6444B8)),
  BadgeTier.legendary: (Color(0xFFEFB23A), Color(0xFFC4841A)),
};

Path _burst(int points, double outer, double inner, {double round = 0}) {
  final path = Path();
  final step = pi / points;
  Offset at(double a, double r) => Offset(cos(a) * r, sin(a) * r);
  for (var i = 0; i < points; i++) {
    final a = -pi / 2 + i * 2 * step;
    final tip = at(a, outer + round);
    final from = at(a - step, inner), to = at(a + step, inner);
    if (i == 0) path.moveTo(from.dx, from.dy);
    path.quadraticBezierTo(tip.dx, tip.dy, to.dx, to.dy);
  }
  return path..close();
}

Path _hexagon(double r) {
  final path = Path();
  Offset corner(int i) => Offset(cos(-pi / 2 + i * pi / 3) * r, sin(-pi / 2 + i * pi / 3) * r);
  for (var i = 0; i < 6; i++) {
    final here = corner(i), before = corner(i - 1), after = corner(i + 1);
    final start = Offset.lerp(here, before, 0.26)!, end = Offset.lerp(here, after, 0.26)!;
    i == 0 ? path.moveTo(start.dx, start.dy) : path.lineTo(start.dx, start.dy);
    path.quadraticBezierTo(here.dx, here.dy, end.dx, end.dy);
  }
  return path..close();
}

final Map<BadgeTier, Path> _bodies = {
  BadgeTier.common: Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 42)),
  BadgeTier.rare: _burst(14, 47, 41, round: 1),
  BadgeTier.epic: _hexagon(47),
  BadgeTier.legendary: _burst(18, 54, 39.5),
};

const _grey = <double>[0.26, 0.52, 0.09, 0, 34, 0.26, 0.52, 0.09, 0, 34, 0.26, 0.52, 0.09, 0, 34, 0, 0, 0, 0.62, 0];

class MedalPainter extends CustomPainter {
  const MedalPainter({required this.art, required this.tier, required this.earned, required this.progress, required this.pal});
  final String art;
  final BadgeTier tier;
  final bool earned;
  final double progress;
  final Pal pal;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 100);
    earned ? _earned(canvas) : _waiting(canvas);
    canvas.restore();
  }

  void _earned(Canvas canvas) {
    final (light, deep) = _metal[tier]!;
    final body = _bodies[tier]!;
    final paint = Paint()..isAntiAlias = true;
    if (tier.index >= BadgeTier.epic.index) {
      canvas.drawPath(shape('M-24 24 L-34 50 L-22 46 L-15 55 L-6 30 Z'), paint..color = const Color(0xFFC83A45));
      canvas.drawPath(shape('M24 24 L34 50 L22 46 L15 55 L6 30 Z'), paint..color = const Color(0xFFA12934));
    }
    canvas.save();
    if (tier.index >= BadgeTier.epic.index) canvas.translate(0, -4);
    canvas.drawPath(body, paint..color = deep);
    canvas.save();
    canvas.clipPath(body);
    canvas.drawPath(body.shift(const Offset(-2.4, -3)), paint..color = light);
    canvas.restore();
    canvas.drawCircle(const Offset(0, 1), 34, paint..color = deep.withValues(alpha: 0.55));
    canvas.drawCircle(Offset.zero, 33, paint..color = Color.lerp(light, Colors.white, 0.84)!);
    canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 37.4),
        -2.7,
        1.1,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.4
          ..color = Colors.white.withValues(alpha: 0.6));
    paintArt(canvas, art, const Rect.fromLTWH(-22, -22, 44, 44));
    canvas.restore();
  }

  void _waiting(Canvas canvas) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    final circle = Rect.fromCircle(center: Offset.zero, radius: 41);
    canvas.drawCircle(Offset.zero, 34, Paint()..color = pal.dark ? pal.background : pal.soft);
    canvas.drawOval(circle, ring..color = pal.track);
    if (progress > 0) canvas.drawArc(circle, -pi / 2, 2 * pi * progress, false, ring..color = pal.link);
    canvas.saveLayer(const Rect.fromLTWH(-30, -30, 60, 60), Paint()..colorFilter = const ColorFilter.matrix(_grey));
    paintArt(canvas, art, const Rect.fromLTWH(-20, -20, 40, 40));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MedalPainter old) => old.art != art || old.tier != tier || old.earned != earned || old.progress != progress || old.pal != pal;
}

class Medal extends StatelessWidget {
  const Medal(this.badge, {super.key, this.size = 80});
  final Badge badge;
  final double size;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.square(size), painter: MedalPainter(art: badge.art, tier: badge.tier, earned: badge.earned, progress: badge.progress, pal: context.pal)),
      );
}
