import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Badge;

import '../domain/campus_places.dart';
import '../domain/badges.dart';
import '../domain/grades.dart' show decimalComma;
import '../domain/time_utils.dart';
import '../domain/year_recap.dart';
import 'art.dart';
import 'fox.dart';
import 'fox_actor.dart';
import 'medal.dart';
import 'season_sky.dart' show paintFir;
import 'theme.dart';

const yearInk = Color(0xFFF6F2E9);
const yearAccent = Color(0xFFFFDDA6);
const yearSnowInk = Color(0xFF0C142B);
const _warm = Color(0xFFFFCF87);

class YearTone {
  const YearTone(this.top, this.low, this.far, this.near, this.fir, this.snow);
  final Color top;
  final Color low;
  final Color far;
  final Color near;
  final Color fir;
  final Color snow;

  Color behind(double part) => Color.lerp(top, low, part)!;

  static YearTone lerp(YearTone a, YearTone b, double t) => YearTone(Color.lerp(a.top, b.top, t)!, Color.lerp(a.low, b.low, t)!, Color.lerp(a.far, b.far, t)!, Color.lerp(a.near, b.near, t)!, Color.lerp(a.fir, b.fir, t)!, Color.lerp(a.snow, b.snow, t)!);
}

const _evening = <(double, YearTone)>[
  (0, YearTone(Color(0xFF1B2750), Color(0xFF5E4F7E), Color(0xFF3E4273), Color(0xFF28305C), Color(0xFF1A2147), Color(0xFF9AA8D0))),
  (0.3, YearTone(Color(0xFF0E1734), Color(0xFF2C3F71), Color(0xFF24345F), Color(0xFF182449), Color(0xFF0F1836), Color(0xFF8497C4))),
  (0.75, YearTone(Color(0xFF0A1129), Color(0xFF22355F), Color(0xFF1C2B52), Color(0xFF131D3E), Color(0xFF0C142D), Color(0xFF7F92C0))),
  (1, YearTone(Color(0xFF23345F), Color(0xFF9A6A78), Color(0xFF5B4F78), Color(0xFF323862), Color(0xFF20274B), Color(0xFFB4ABC9))),
];

YearTone yearTone(double at) {
  for (var i = 1; i < _evening.length; i++) {
    final (from, a) = _evening[i - 1];
    final (to, b) = _evening[i];
    if (at <= to) return YearTone.lerp(a, b, ((at - from) / (to - from)).clamp(0.0, 1.0));
  }
  return _evening.last.$2;
}

enum YearScene { intro, pairs, hours, busiest, subjects, place, walk, grades, tickets, focus, deadlines, badges, type, wish, share }

class YearPageData {
  const YearPageData(this.scene, {this.title = '', this.lines = const [], this.figure = '', this.names = const [], this.bars = const [], this.badges = const [], this.art = ''});
  final YearScene scene;
  final String title;
  final List<String> lines;
  final String figure;
  final List<String> names;
  final List<int> bars;
  final List<Badge> badges;
  final String art;

  bool get counts => const {YearScene.pairs, YearScene.hours, YearScene.tickets, YearScene.focus, YearScene.deadlines}.contains(scene);

  String get spoken => [title, figure, ...names, ...lines].where((s) => s.isNotEmpty).join('. ');
}

List<YearPageData> yearPages(YearRecap r, YearGrades g, Map<String, String> names) {
  final since = r.since;
  final badges = [for (final b in badgesFor(const BadgeFacts())) if (r.badges.contains(b.id)) Badge(id: b.id, art: b.art, title: b.title, goal: b.goal, tier: b.tier, target: 1, value: 1)]..sort((a, b) => b.tier.index - a.tier.index);
  final busiest = parseYmd(r.busiest);
  final type = yearType(r);
  final average = g.average;
  return [
    YearPageData(YearScene.intro, title: 'Твой год в\u00A0ДонНТУ', figure: '${r.year}'),
    if (r.pairs > 0)
      YearPageData(YearScene.pairs, title: 'Пары $since', figure: '${r.pairs}', lines: [
        '${r.days} ${plural(r.days, 'учебный день', 'учебных дня', 'учебных дней')}',
        if (r.early > 0) '${r.early} ${plural(r.early, 'раз', 'раза', 'раз')} к\u00A0первой паре',
      ]),
    if (r.hours >= 2)
      YearPageData(YearScene.hours, title: 'Часы на\u00A0парах', figure: '${r.hours}', lines: [if (r.hours >= 48) 'Это ${r.hours ~/ 24} ${plural(r.hours ~/ 24, 'сутки', 'суток', 'суток')} без перерыва на\u00A0сон']),
    if (busiest != null && r.busiestPairs > 1) YearPageData(YearScene.busiest, title: '${pluralLessons(r.busiestPairs)} за\u00A0день', bars: r.weekdays, lines: [r.peaks > 1 ? 'Таких дней: ${r.peaks}' : 'Рекорд ${formatDayDate(busiest)}', 'Больше всего пар: ${_topDay(r.weekdays)}']),
    if (r.subjects.isNotEmpty && r.subjects.first.count > 1) YearPageData(YearScene.subjects, title: 'Чаще всего', names: [for (final s in r.subjects) '${s.name}, ${pluralLessons(s.count)}'], bars: [for (final s in r.subjects) s.count]),
    if (r.room.count > 1)
      YearPageData(YearScene.place, title: 'Аудитория года', figure: r.room.name, lines: [
        pluralLessons(r.room.count),
        if (r.teacher.count > 1) 'Преподаватель года: ${names[r.teacher.name] ?? r.teacher.name}, ${pluralLessons(r.teacher.count)}',
      ]),
    if (r.walked >= 1000) YearPageData(YearScene.walk, title: 'Пешком между корпусами', figure: kilometers(r.walked), lines: ['Как ${r.walked ~/ 400} ${plural(r.walked ~/ 400, 'круг', 'круга', 'кругов')} по\u00A0стадиону']),
    if (average != null)
      YearPageData(YearScene.grades, title: 'Средний балл', figure: decimalComma(average), lines: [
        '${g.graded} ${plural(g.graded, 'оценка', 'оценки', 'оценок')}${g.credits > 0 ? ' и\u00A0${g.credits} ${plural(g.credits, 'зачёт', 'зачёта', 'зачётов')}' : ''} за\u00A0${r.year}\u00A0год',
        if (g.fives > 0) 'Пятёрок: ${g.fives}',
      ])
    else if (g.credits > 0)
      YearPageData(YearScene.grades, title: 'Сдано зачётов', figure: '${g.credits}'),
    if (r.tickets > 0) YearPageData(YearScene.tickets, title: 'Выучено билетов', figure: '${r.tickets}'),
    if (r.studied >= 5) YearPageData(YearScene.focus, title: r.studied >= 120 ? 'Часы с\u00A0таймером' : 'Минуты с\u00A0таймером', figure: r.studied >= 120 ? '${r.studied ~/ 60}' : '${r.studied}', lines: [if (r.studied >= 120 && r.studied % 60 > 0) 'Точнее, ${formatDuration(r.studied)}']),
    if (r.deadlines > 0) YearPageData(YearScene.deadlines, title: 'Закрыто дедлайнов', figure: '${r.deadlines}'),
    if (badges.isNotEmpty) YearPageData(YearScene.badges, title: '${badges.length} ${plural(badges.length, 'достижение', 'достижения', 'достижений')}', badges: badges.take(6).toList(), lines: ['Самое редкое: ${badges.first.title}']),
    YearPageData(YearScene.type, title: type.title, lines: [type.joke], art: type.art),
    YearPageData(YearScene.wish, title: 'С\u00A0Новым годом!', figure: '${r.year + 1}', lines: const ['Лёгкой сессии и\u00A0хороших каникул']),
    const YearPageData(YearScene.share),
  ];
}

String _topDay(List<int> days) {
  var best = 0;
  for (var i = 1; i < days.length; i++) {
    if (days[i] > days[best]) best = i;
  }
  return dayNames[best + 1].toLowerCase();
}

TextPainter _type(String text, TextStyle style, double width, {int lines = 1, TextAlign align = TextAlign.left}) => TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: lines, ellipsis: '…', textAlign: align)..layout(maxWidth: width);

double yearRise(double t) => Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));

class YearSet {
  YearSet({required this.page, required this.size, required this.ground, required this.unit, required this.pal}) {
    if (page.scene == YearScene.busiest) _buildBars();
  }
  final YearPageData page;
  final Size size;
  final double ground;
  final double unit;
  final Pal pal;
  final List<Rect> _bars = [];
  final List<TextPainter> _marks = [];
  final List<TextPainter> _days = [];
  double age = 0;

  double get stage =>
      unit *
      switch (page.scene) {
        YearScene.busiest => 262,
        YearScene.place => 246,
        YearScene.badges => 330,
        YearScene.type => 270,
        _ => 150,
      };

  double get foxScale => 1.5 * unit;

  void _buildBars() {
    final top = page.bars.reduce(max);
    final used = [for (var i = 0; i < 7; i++) if (page.bars[i] > 0) i];
    final left = size.width * 0.33, right = size.width - 20;
    final step = (right - left + 10 * unit) / used.length;
    for (final (k, i) in used.indexed) {
      final strong = page.bars[i] == top;
      _bars.add(Rect.fromLTWH(left + k * step, 0, step - 10 * unit, max(8 * unit, 196 * unit * page.bars[i] / top)));
      _marks.add(_type('${page.bars[i]}', T.heading.copyWith(fontSize: 15 * unit, height: 1.2, fontWeight: strong ? FontWeight.w700 : FontWeight.w500, color: strong ? yearAccent : yearInk), step));
      _days.add(_type(dayShort[i + 1], T.captionSemi.copyWith(fontSize: 13 * unit, color: yearSnowInk), step));
    }
  }

  double get foxX => switch (page.scene) {
        YearScene.hours || YearScene.badges => size.width * 0.5,
        YearScene.busiest => size.width * 0.17,
        YearScene.share => size.width + 90 * unit,
        _ => size.width * 0.24,
      };

  FoxMode get foxMode => switch (page.scene) {
        YearScene.hours => FoxMode.sleep,
        YearScene.subjects || YearScene.tickets || YearScene.focus => FoxMode.read,
        YearScene.place || YearScene.badges => FoxMode.watch,
        YearScene.type => switch (page.art) {
            'cards' || 'quill' => FoxMode.read,
            'cocoa' => FoxMode.sleep,
            'comet' || 'compass' => FoxMode.watch,
            _ => FoxMode.sit,
          },
        _ => FoxMode.sit,
      };

  bool get greets => page.scene == YearScene.intro || page.scene == YearScene.grades || page.scene == YearScene.deadlines || page.scene == YearScene.wish;

  void paint(Canvas canvas, YearTone tone, double alpha, {bool still = false}) {
    if (alpha <= 0) return;
    final t = still ? 99.0 : age - 0.4;
    final paint = switch (page.scene) {
      YearScene.busiest => () => _paintBars(canvas, tone, t),
      YearScene.place => () => _paintDoor(canvas, tone, t),
      YearScene.walk => () => _paintPaws(canvas, t),
      YearScene.badges => () => _paintMedals(canvas, t),
      YearScene.type => () => _paintType(canvas, t),
      YearScene.wish => () => _paintFire(canvas, t),
      _ => null,
    };
    if (paint == null) return;
    if (alpha < 1) {
      canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.black.withValues(alpha: alpha));
    } else {
      canvas.save();
    }
    canvas.translate(0, ground);
    paint();
    canvas.restore();
  }

  void _paintBars(Canvas canvas, YearTone tone, double t) {
    final top = _bars.map((b) => b.height).reduce(max);
    final paint = Paint()..isAntiAlias = true;
    for (final (i, b) in _bars.indexed) {
      final h = b.height * yearRise((t - i * 0.06) / 0.9);
      if (h > 0) {
        final strong = b.height == top;
        canvas.drawRRect(RRect.fromLTRBAndCorners(b.left, -h, b.right, 2, topLeft: Radius.circular(8 * unit), topRight: Radius.circular(8 * unit)), paint..color = strong ? yearAccent : Color.lerp(tone.near, yearInk, 0.34)!);
      }
      _marks[i].paint(canvas, Offset(b.center.dx - _marks[i].width / 2, -h - 24 * unit));
      _days[i].paint(canvas, Offset(b.center.dx - _days[i].width / 2, 14 * unit));
    }
  }

  void _paintDoor(Canvas canvas, YearTone tone, double t) {
    final h = 214 * unit;
    final d = Rect.fromLTWH(size.width * 0.52, -h, h * 0.6, h);
    final open = 0.26 * yearRise((t - 0.2) / 1.1);
    final paint = Paint()..isAntiAlias = true;
    final light = Path()
      ..moveTo(d.left, 0)
      ..lineTo(d.left + d.width * open, 0)
      ..lineTo(d.left - d.width * 0.1, 60 * unit)
      ..lineTo(d.left - d.width * 0.95, 60 * unit)
      ..close();
    canvas.drawPath(light, paint..color = _warm.withValues(alpha: 0.5 * open / 0.26));
    canvas.drawRRect(RRect.fromRectAndCorners(Rect.fromLTRB(d.left - 9 * unit, d.top - 9 * unit, d.right + 9 * unit, 1), topLeft: Radius.circular(10 * unit), topRight: Radius.circular(10 * unit)), paint..color = Color.lerp(tone.near, yearInk, 0.12)!);
    canvas.drawRect(d, paint..color = _warm);
    canvas.save();
    canvas.translate(d.right, 0);
    canvas.scale(1 - open, 1);
    canvas.translate(-d.right, 0);
    canvas.drawRect(d, paint..color = const Color(0xFF3A5490));
    final panel = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * unit
      ..color = const Color(0xFF5B76B4);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(d.left + 16 * unit, d.top + h * 0.55, d.right - 16 * unit, -18 * unit), Radius.circular(5 * unit)), panel);
    final plate = Rect.fromLTWH(d.left + 18 * unit, d.top + h * 0.18, d.width - 36 * unit, 40 * unit);
    canvas.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(6 * unit)), paint..color = yearInk);
    final label = _type(page.figure, T.display.copyWith(fontSize: 25 * unit, height: 1, color: yearSnowInk), double.infinity);
    final k = min(1.0, (plate.width - 10 * unit) / label.width);
    canvas.save();
    canvas.translate(plate.center.dx, plate.center.dy);
    canvas.scale(k);
    label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
    canvas.restore();
    canvas.drawCircle(Offset(d.left + 13 * unit, d.top + h * 0.48), 4 * unit, paint..color = _warm);
    canvas.restore();
  }

  void _paintMedals(Canvas canvas, double t) {
    final list = page.badges;
    final perRow = list.length <= 3 ? list.length : (list.length / 2).ceil();
    final side = min(size.width * 0.24, 98 * unit);
    for (final (i, b) in list.indexed) {
      final row = i ~/ perRow, col = i % perRow;
      final inRow = row == 0 ? perRow : list.length - perRow;
      final show = yearRise((t - i * 0.09) / 0.6);
      if (show <= 0) continue;
      canvas.save();
      canvas.translate(size.width / 2 + (col - (inRow - 1) / 2) * side * 1.2 - side / 2, -stage + side * (0.1 + row * 1.14) + 10 * unit * (1 - show));
      canvas.saveLayer(Rect.fromLTWH(-side * 0.2, -side * 0.2, side * 1.4, side * 1.4), Paint()..color = Colors.black.withValues(alpha: show));
      MedalPainter(art: b.art, tier: b.tier, earned: true, progress: 1, pal: pal).paint(canvas, Size.square(side));
      canvas.restore();
      canvas.restore();
    }
  }

  void _paintType(Canvas canvas, double t) {
    final show = yearRise(t / 0.9);
    if (show <= 0) return;
    final side = 128 * unit;
    final at = Offset(size.width * 0.66, -stage + side * 0.78 + 12 * unit * (1 - show));
    final halo = side * 1.05;
    canvas.drawCircle(at, halo, Paint()..shader = RadialGradient(colors: [_warm.withValues(alpha: 0.3 * show), _warm.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: at, radius: halo)));
    canvas.saveLayer(Rect.fromCircle(center: at, radius: side), Paint()..color = Colors.black.withValues(alpha: show));
    paintArt(canvas, page.art, Rect.fromCenter(center: at, width: side, height: side));
    canvas.restore();
  }

  void _paintPaws(Canvas canvas, double t) {
    final ink = Paint()..isAntiAlias = true;
    const count = 11;
    for (var i = 0; i < count; i++) {
      final seen = ((t - i * 0.16) / 0.3).clamp(0.0, 1.0);
      if (seen == 0) continue;
      ink.color = const Color(0xFF3E5C86).withValues(alpha: 0.5 * seen);
      canvas.save();
      canvas.translate(size.width * (0.34 + i * 0.062), unit * (i.isEven ? 26 : 38));
      canvas.rotate(pi / 2 - 0.1);
      canvas.scale(unit * (0.7 + 0.3 * seen));
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, 2), width: 9, height: 7.5), ink);
      for (final (x, y) in const [(-5.2, -4.0), (-1.9, -6.8), (1.9, -6.8), (5.2, -4.0)]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 3, height: 4.2), ink);
      }
      canvas.restore();
    }
  }

  void _paintFire(Canvas canvas, double t) {
    final paint = Paint()
      ..isAntiAlias = true
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (var n = 0; n < 5; n++) {
      final u = t > 90 ? 0.45 : (t - 0.2 - n * 1.1) / 2.4;
      if (u <= 0 || u >= 1 || (t > 90 && n > 2)) continue;
      final center = Offset(size.width * const [0.72, 0.4, 0.86, 0.56, 0.78][n], -unit * const [262, 214, 190, 280, 236][n]);
      final far = Curves.easeOutCubic.transform(u) * const [58, 44, 38, 52, 46][n] * unit;
      final fade = (1.5 * (1 - u)).clamp(0.0, 1.0);
      final color = Color.lerp(_warm, const Color(0xFFF7B4C0), const [0.0, 0.7, 0.3, 0.9, 0.1][n])!;
      for (var i = 0; i < 18; i++) {
        final a = i * 2 * pi / 18 + n;
        final reach = far * (i.isEven ? 1 : 0.68);
        final way = Offset(cos(a), sin(a));
        final sink = Offset(0, 14 * unit * u * u);
        canvas.drawLine(center + way * reach * 0.72 + sink, center + way * reach + sink, paint
          ..strokeWidth = (1.9 - u) * unit
          ..color = color.withValues(alpha: 0.9 * fade));
      }
    }
  }
}

final _stars = [for (var i = 0, r = Random(9); i < 46; i++) (x: r.nextDouble(), y: pow(r.nextDouble(), 1.3).toDouble(), size: 0.5 + r.nextDouble() * 0.7, phase: r.nextDouble() * 6)];
final _flakes = [for (var i = 0, r = Random(4); i < 22; i++) (x: r.nextDouble(), y: r.nextDouble(), size: 0.6 + r.nextDouble() * 0.8, speed: 0.6 + r.nextDouble() * 0.6)];

const yearNearShift = 0.55;

double _nearHill(double x) => 92 + 13 * sin(x / 170) + 7 * sin(x / 71 + 1);

double _farHill(double x) => 140 + 20 * sin(x / 210 + 2) + 9 * sin(x / 83);

void _hill(Canvas canvas, Size size, double ground, double unit, double shift, double Function(double x) high, Paint paint) {
  final path = Path()..moveTo(-2, ground + 4);
  for (var x = -2.0; x <= size.width + 8; x += 8) {
    path.lineTo(x, ground - high((x + shift) / unit) * unit);
  }
  canvas.drawPath(
      path
        ..lineTo(size.width + 8, ground + 4)
        ..close(),
      paint);
}

void _campus(Canvas canvas, double x, double base, double unit, YearTone tone, int seed) {
  final paint = Paint()..isAntiAlias = true;
  final body = Color.lerp(tone.near, tone.far, 0.45)!;
  final wall = paint..color = body;
  final long = Rect.fromLTRB(x, base - 46 * unit, x + 168 * unit, base + 30 * unit);
  final tower = Rect.fromLTRB(x + 62 * unit, base - 72 * unit, x + 106 * unit, base + 30 * unit);
  canvas
    ..drawRect(long, wall)
    ..drawRect(tower, wall)
    ..drawRect(Rect.fromLTRB(x + 83 * unit, base - 90 * unit, x + 85 * unit, base - 72 * unit), wall);
  final r = Random(seed);
  for (var row = 0; row < 3; row++) {
    for (var col = 0; col < 13; col++) {
      final lit = r.nextDouble() < 0.42;
      canvas.drawRect(Rect.fromLTWH(x + (6 + col * 12.4) * unit, base + (-39 + row * 13) * unit, 6.4 * unit, 7 * unit), paint..color = lit ? _warm.withValues(alpha: 0.9) : tone.near.withValues(alpha: 0.6));
    }
  }
  for (var col = 0; col < 3; col++) {
    canvas.drawRect(Rect.fromLTWH(x + (69 + col * 12) * unit, base - 63 * unit, 6.4 * unit, 9 * unit), paint..color = _warm.withValues(alpha: 0.9));
  }
}

void paintYearWorld(Canvas canvas, Size size, double ground, double unit, double camera, double at, double time, {bool moon = true, bool campus = true}) {
  final tone = yearTone(at);
  final paint = Paint()..isAntiAlias = true;
  final sky = Rect.fromLTRB(0, 0, size.width, ground);
  canvas.drawRect(Offset.zero & size, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.top, tone.low]).createShader(sky));
  final night = 1 - ((at - 0.85) / 0.15).clamp(0.0, 1.0);
  for (final s in _stars) {
    final x = (s.x * size.width - camera * size.width * 0.03) % size.width;
    canvas.drawCircle(Offset(x, s.y * (ground - 170 * unit)), s.size * unit, paint..color = yearInk.withValues(alpha: (0.5 + 0.18 * sin(time * 0.7 + s.phase)) * (0.25 + 0.75 * night)));
  }
  if (night > 0 && moon) {
    final spot = Offset(size.width * (0.84 - 0.1 * at), ground - (330 + 40 * at) * unit);
    canvas.drawCircle(spot, 66 * unit, Paint()..shader = RadialGradient(colors: [yearInk.withValues(alpha: 0.2 * night), yearInk.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: spot, radius: 66 * unit)));
    canvas.drawCircle(spot, 19 * unit, paint..color = yearInk.withValues(alpha: 0.94 * night));
  } else if (night <= 0) {
    final sun = Offset(size.width * 0.7, ground - 120 * unit);
    canvas.drawCircle(sun, 210 * unit, Paint()..shader = RadialGradient(colors: [_warm.withValues(alpha: 0.34), _warm.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: sun, radius: 210 * unit)));
  }
  final farShift = camera * size.width * 0.2;
  _hill(canvas, size, ground, unit, farShift, _farHill, paint..color = tone.far);
  final campusStep = size.width * 1.5;
  for (var i = (farShift / campusStep).floor() - 1; campus && i * campusStep - farShift < size.width; i++) {
    final x = i * campusStep - farShift + size.width * 0.42;
    _campus(canvas, x, ground - (_farHill((x + farShift) / unit + 84) - 6) * unit, unit, tone, i + 40);
  }
  final nearShift = camera * size.width * yearNearShift;
  final firs = Paint()..isAntiAlias = true..color = tone.fir;
  final step = 27 * unit;
  for (var i = ((nearShift - 40 * unit) / step).floor(); i * step - nearShift < size.width + 40 * unit; i++) {
    final wild = (sin(i * 12.9898) * 43758.5453) % 1;
    if (wild < 0.34) continue;
    final world = i * step + wild * 14 * unit;
    paintFir(canvas, Offset(world - nearShift, ground - (_nearHill(world / unit) - 5) * unit), (30 + 46 * ((wild * 7) % 1)) * unit, firs);
  }
  _hill(canvas, size, ground, unit, nearShift, _nearHill, paint..color = tone.near);
  final band = Rect.fromLTRB(0, ground - 8 * unit, size.width, size.height);
  _hill(canvas, size, ground, unit, nearShift, (x) => 5 + 3 * sin(x / 96), Paint()..color = tone.snow);
  canvas.drawRect(Rect.fromLTRB(0, ground, size.width, size.height), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.snow, Color.lerp(tone.snow, tone.near, 0.22)!]).createShader(band));
  for (final f in _flakes) {
    final y = (f.y * ground + time * 11 * f.speed * unit) % ground;
    final x = (f.x * size.width + sin(time * 0.4 + f.y * 9) * 8 * unit - nearShift * 0.6) % size.width;
    canvas.drawCircle(Offset(x, y), 1.5 * f.size * unit, paint..color = yearInk.withValues(alpha: 0.5));
  }
}

void paintYearFox(Canvas canvas, FoxActor fox, double ground, String outfit) {
  canvas.drawOval(Rect.fromCenter(center: Offset(fox.x, ground + 1), width: 52 * fox.scale, height: 7 * fox.scale), Paint()..color = yearSnowInk.withValues(alpha: 0.2));
  fox.paint(canvas, ground, outfit: outfit);
}

typedef YearFact = ({String value, String label});

List<YearFact> yearFacts(YearRecap r, YearGrades g, {bool grades = false}) => [
      if (grades && g.average != null) (value: decimalComma(g.average), label: 'средний балл'),
      if (r.pairs > 0) (value: '${r.pairs}', label: '${plural(r.pairs, 'пара', 'пары', 'пар')} ${r.since}'),
      if (r.hours > 1) (value: '${r.hours}', label: '${plural(r.hours, 'час', 'часа', 'часов')} на\u00A0парах'),
      if (r.tickets > 0) (value: '${r.tickets}', label: plural(r.tickets, 'билет выучен', 'билета выучено', 'билетов выучено')),
      if (r.deadlines > 0) (value: '${r.deadlines}', label: plural(r.deadlines, 'дедлайн закрыт', 'дедлайна закрыто', 'дедлайнов закрыто')),
      if (r.studied >= 60) (value: '${r.studied ~/ 60}', label: '${plural(r.studied ~/ 60, 'час', 'часа', 'часов')} с\u00A0таймером'),
      if (r.badges.isNotEmpty) (value: '${r.badges.length}', label: plural(r.badges.length, 'достижение', 'достижения', 'достижений')),
      if (r.busiestPairs > 1) (value: '${r.busiestPairs}', label: '${plural(r.busiestPairs, 'пара', 'пары', 'пар')} за\u00A0день, рекорд'),
    ].take(6).toList();

const yearCardSize = Size(1080, 1920);

void paintYearCard(Canvas canvas, YearRecap r, YearGrades g, {bool grades = false, String outfit = ''}) {
  const w = 1080.0, side = 84.0;
  const ground = 1700.0;
  paintYearWorld(canvas, yearCardSize, ground, 2.1, 0.2, 0.42, 3, moon: false);
  final type = yearType(r);
  final year = _type('${r.year}', T.display.copyWith(fontSize: 330, height: 1, letterSpacing: -8, color: yearAccent), w);
  year.paint(canvas, const Offset(side - 14, 96));
  var y = 96 + year.height + 14;
  final title = _type(type.title, T.display.copyWith(fontSize: 76, height: 1.12, color: yearInk), w - side * 2, lines: 2);
  title.paint(canvas, Offset(side, y));
  y += title.height + 18;
  final joke = _type(type.joke, T.heading.copyWith(fontSize: 38, height: 1.32, fontWeight: FontWeight.w500, color: yearInk), w - side * 2, lines: 3);
  joke.paint(canvas, Offset(side, y));
  y += joke.height + 56;
  const column = (w - side * 2 - 40) / 2;
  for (final (i, f) in yearFacts(r, g, grades: grades).indexed) {
    final at = Offset(side + (i % 2) * (column + 40), y + (i ~/ 2) * 206);
    final value = _type(f.value, T.display.copyWith(fontSize: 104, height: 1, color: yearAccent), column);
    value.paint(canvas, at);
    _type(f.label, T.heading.copyWith(fontSize: 36, height: 1.2, fontWeight: FontWeight.w500, color: yearInk), column, lines: 2).paint(canvas, at + Offset(0, value.height + 4));
  }
  canvas.save();
  canvas.translate(w - 440, ground + 26 - foxGround * 6.2);
  canvas.scale(6.2);
  paintFox(canvas, FoxLook(mode: FoxMode.wave, time: 1.2, outfit: outfit));
  canvas.restore();
  final name = _type('Мой ДонНТУ', T.heading.copyWith(fontSize: 44, height: 1.2, color: yearSnowInk), w);
  name.paint(canvas, Offset(side, ground + (1920 - ground) / 2 - name.height / 2 + 8));
}

Future<Uint8List> yearImage(YearRecap r, YearGrades g, {bool grades = false, String outfit = ''}) async {
  final recorder = ui.PictureRecorder();
  paintYearCard(Canvas(recorder), r, g, grades: grades, outfit: outfit);
  final picture = recorder.endRecording();
  final image = await picture.toImage(yearCardSize.width.toInt(), yearCardSize.height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

class YearCardPainter extends CustomPainter {
  const YearCardPainter(this.recap, this.marks, {required this.grades, required this.outfit});
  final YearRecap recap;
  final YearGrades marks;
  final bool grades;
  final String outfit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.06)));
    canvas.scale(size.width / yearCardSize.width);
    paintYearCard(canvas, recap, marks, grades: grades, outfit: outfit);
    canvas.restore();
  }

  @override
  bool shouldRepaint(YearCardPainter old) => old.grades != grades || old.recap != recap || old.outfit != outfit;
}
