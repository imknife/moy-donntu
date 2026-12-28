import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Badge;

import '../domain/badges.dart';
import '../domain/grades.dart' show decimalComma;
import '../domain/time_utils.dart';
import '../domain/year_recap.dart';
import 'art.dart';
import 'fox.dart';
import 'fox_actor.dart';
import 'medal.dart';
import 'theme.dart';

class YearTone {
  const YearTone(this.back, this.band, this.accent, this.ink);
  final Color back;
  final Color band;
  final Color accent;
  final Color ink;

  static YearTone lerp(YearTone a, YearTone b, double t) => YearTone(Color.lerp(a.back, b.back, t)!, Color.lerp(a.band, b.band, t)!, Color.lerp(a.accent, b.accent, t)!, Color.lerp(a.ink, b.ink, t)!);
}

const _inkLight = Color(0xFF1B2230);
const _inkDark = Color(0xFFF4F1EA);

const yearTonesLight = [
  YearTone(Color(0xFFE4F0FC), Color(0xFFBBD9F5), Color(0xFF0C4E8F), _inkLight),
  YearTone(Color(0xFFFFF0DC), Color(0xFFFAD9AE), Color(0xFF8C3D06), _inkLight),
  YearTone(Color(0xFFE2F5EA), Color(0xFFB4E2C9), Color(0xFF0D5C43), _inkLight),
  YearTone(Color(0xFFF1ECFF), Color(0xFFD5CAFB), Color(0xFF4A30B0), _inkLight),
  YearTone(Color(0xFFFDEAF0), Color(0xFFF7C8D7), Color(0xFF9C1846), _inkLight),
];

const yearTonesDark = [
  YearTone(Color(0xFF12233A), Color(0xFF1E3D5F), Color(0xFF8FCBFF), _inkDark),
  YearTone(Color(0xFF2B1E13), Color(0xFF4A321D), Color(0xFFFFC583), _inkDark),
  YearTone(Color(0xFF10291F), Color(0xFF1C4837), Color(0xFF82E3BA), _inkDark),
  YearTone(Color(0xFF211B40), Color(0xFF372E63), Color(0xFFC6B8FF), _inkDark),
  YearTone(Color(0xFF321625), Color(0xFF54263F), Color(0xFFFFAECA), _inkDark),
];

YearTone yearTone(int index, bool dark) => (dark ? yearTonesDark : yearTonesLight)[index % yearTonesLight.length];

enum YearScene { intro, pairs, hours, busiest, subjects, place, grades, tickets, focus, deadlines, badges, type, wish, share }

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
    YearPageData(YearScene.wish, title: 'С\u00A0Новым годом!', figure: '${r.year + 1}', lines: const ['Лёгкой сессии и\u00A0коротких окон']),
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

class _Glyph {
  _Glyph(this.text, this.x, this.base);
  final TextPainter text;
  final double x;
  final double base;
}

TextPainter _type(String text, TextStyle style, double width, {int lines = 1, TextAlign align = TextAlign.left}) => TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: lines, ellipsis: '…', textAlign: align)..layout(maxWidth: width);

double _drop(double t) {
  if (t <= 0) return 1;
  if (t < 0.36) return 1 - pow(t / 0.36, 2).toDouble();
  if (t < 0.62) return 0.09 * sin(pi * (t - 0.36) / 0.26);
  return 0;
}

double _pop(double t) => t <= 0 ? 0 : (t >= 0.5 ? 1 : Curves.easeOutBack.transform(t / 0.5));

const _capHeight = 0.7;

class YearSet {
  YearSet({required this.page, required this.tone, required this.size, required this.ground, required this.room, required this.unit, required this.pal}) {
    _build();
  }
  final YearPageData page;
  final YearTone tone;
  final Size size;
  final double ground;
  final double room;
  final double unit;
  final Pal pal;
  final List<_Glyph> _glyphs = [];
  final List<Rect> _blocks = [];
  final List<TextPainter> _marks = [];
  final List<TextPainter> _days = [];
  double _cap = 0;
  double age = 0;
  double struck = -1;

  double get ledge => 12 * unit;

  void _build() {
    final w = size.width;
    if (page.figure.isNotEmpty && page.scene != YearScene.place) {
      final wide = page.scene == YearScene.hours ? w - 170 * unit : w * 0.86;
      TextStyle style(double s) => T.display.copyWith(fontSize: s, height: 1, letterSpacing: 0, color: tone.accent, fontFeatures: const []);
      final probe = _type(page.figure, style(100), double.infinity).width;
      final fs = min(min(290 * unit, (room - foxTop * foxScale * 0.98) / _capHeight), wide / probe * 100);
      _cap = fs * _capHeight;
      var total = 0.0;
      final parts = [for (final ch in page.figure.split('')) _type(ch, style(fs), double.infinity)];
      final widths = [for (final p in parts) p.width];
      total = widths.fold(0, (a, b) => a + b);
      var x = page.scene == YearScene.hours ? w - 26 * unit - total : (w - total) / 2;
      for (final p in parts) {
        _glyphs.add(_Glyph(p, x + p.width / 2, p.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
        x += p.width;
      }
    }
    if (page.bars.isNotEmpty) {
      final podium = page.scene == YearScene.subjects;
      final top = page.bars.reduce(max);
      final high = min(room - foxTop * foxScale * 1.02 - ledge, 250 * unit);
      final order = podium ? [1, 0, 2] : [for (var i = 0; i < 7; i++) if (page.bars[i] > 0) i];
      final used = [for (final i in order) if (i < page.bars.length) i];
      final gap = (podium ? 8 : 6) * unit;
      final wide = min(w - 32 * unit, (podium ? 330 : 380) * unit);
      final step = (wide + gap) / used.length;
      final left = (w - wide) / 2;
      for (final (k, i) in used.indexed) {
        final share = page.bars[i] / top;
        final h = podium ? high * (0.4 + 0.6 * share) * (i == 0 ? 1 : 0.86) : max(6 * unit, high * share);
        _blocks.add(Rect.fromLTWH(left + k * step, -h, step - gap, h));
        final onBar = podium || h > 40 * unit;
        _marks.add(_type(podium ? '${i + 1}' : '${page.bars[i]}', T.heading.copyWith(fontSize: (podium ? 34 : 21) * unit, height: 1.1, color: onBar ? tone.back : tone.accent), step));
        _days.add(_type(podium ? '' : dayShort[i + 1], T.captionSemi.copyWith(fontSize: 13 * unit, color: tone.ink), step));
      }
    }
  }

  double get foxScale => 2.2 * unit;

  Rect get _door {
    final h = min(room - 24 * unit, 270 * unit);
    return Rect.fromLTWH(size.width * 0.5 - 6 * unit, -h, h * 0.62, h);
  }

  double get _reach => foxCenter * foxScale;

  int get _tall {
    if (page.scene == YearScene.subjects) return _blocks.length > 1 ? 1 : 0;
    var best = 0;
    for (var i = 1; i < _blocks.length; i++) {
      if (_blocks[i].height > _blocks[best].height) best = i;
    }
    return best;
  }

  double topAt(int i) => _glyphs.isEmpty ? 0 : _cap + ledge - 3 * unit;

  double glyphX(int i) => _glyphs[i.clamp(0, _glyphs.length - 1)].x;

  double get start => switch (page.scene) {
        YearScene.hours => _reach * 0.9,
        YearScene.place => size.width * 0.27,
        YearScene.type || YearScene.grades || YearScene.wish => size.width * 0.26,
        _ => size.width * 0.2,
      };

  ({double x, double y, FoxMode mode, bool right}) get rest => switch (page.scene) {
        YearScene.intro => (x: glyphX(_glyphs.length - 2), y: topAt(0), mode: FoxMode.wave, right: true),
        YearScene.pairs => (x: glyphX(_glyphs.length - 1), y: topAt(0), mode: FoxMode.sit, right: true),
        YearScene.hours => (x: start, y: 0, mode: FoxMode.sit, right: true),
        YearScene.busiest || YearScene.subjects => (x: _blocks[_tall].center.dx, y: _blocks[_tall].height + ledge - 3 * unit, mode: FoxMode.sit, right: true),
        YearScene.place => (x: size.width * 0.27, y: 0, mode: FoxMode.wave, right: true),
        YearScene.grades => (x: glyphX(_glyphs.length - 1), y: topAt(0), mode: FoxMode.sit, right: true),
        YearScene.tickets || YearScene.focus => (x: glyphX(_glyphs.length ~/ 2), y: topAt(0), mode: FoxMode.read, right: true),
        YearScene.deadlines => (x: glyphX(0), y: topAt(0), mode: FoxMode.sit, right: true),
        YearScene.badges => (x: size.width * 0.5, y: 0, mode: FoxMode.watch, right: true),
        YearScene.type => (x: size.width * 0.3, y: 0, mode: _typeMode, right: true),
        YearScene.wish => (x: glyphX(1), y: topAt(0), mode: FoxMode.wave, right: true),
        YearScene.share => (x: size.width + _reach * 2.4, y: 0, mode: FoxMode.sit, right: true),
      };

  FoxMode get _typeMode => switch (page.art) {
        'cards' || 'quill' => FoxMode.read,
        'cocoa' => FoxMode.sleep,
        'comet' || 'compass' => FoxMode.watch,
        _ => FoxMode.wave,
      };

  List<FoxTask> script(double left) {
    void hit() => struck = age;
    double at(double x) => left + x;
    FoxLeap onGlyph(int i) => FoxLeap(at(glyphX(i)), topAt(i), landed: hit);
    final last = _glyphs.length - 1;
    return switch (page.scene) {
      YearScene.intro => [onGlyph(0), if (last > 0) onGlyph(1), if (last > 1) FoxGo(at(glyphX(last - 1))), const FoxDo(FoxMode.wave, 9)],
      YearScene.pairs => [const FoxDo(FoxMode.watch, 0.7), onGlyph(0), if (last > 0) FoxGo(at(glyphX(last)))],
      YearScene.hours => [FoxGo(at(rest.x), push: true), const FoxDo(FoxMode.sit, 0.7), const FoxDo(FoxMode.sleep, 9)],
      YearScene.busiest => [
          for (var i = 0; i <= _tall; i++)
            if (i == _tall || (_blocks[i].center.dx > start && i.isEven)) FoxLeap(at(_blocks[i].center.dx), _blocks[i].height + ledge - 3 * unit, landed: hit),
          const FoxDo(FoxMode.wave, 1.6),
        ],
      YearScene.subjects => [
          FoxLeap(at(_blocks.first.center.dx), _blocks.first.height + ledge - 3 * unit, landed: hit),
          if (_tall > 0) FoxLeap(at(_blocks[_tall].center.dx), _blocks[_tall].height + ledge - 3 * unit, landed: hit),
          const FoxHop(high: 12),
          const FoxDo(FoxMode.wave, 1.6),
        ],
      YearScene.place => [const FoxDo(FoxMode.watch, 1.3), const FoxDo(FoxMode.wave, 1.8), const FoxDo(FoxMode.sit, 9)],
      YearScene.grades => [onGlyph(0), if (last > 0) onGlyph(last), const FoxHop(high: 18), const FoxDo(FoxMode.wave, 1.4)],
      YearScene.tickets || YearScene.focus => [onGlyph(_glyphs.length ~/ 2), const FoxDo(FoxMode.read, 9)],
      YearScene.deadlines => [onGlyph(0), if (last > 0) onGlyph(last), if (last > 0) onGlyph(0), const FoxDo(FoxMode.wave, 1.6)],
      YearScene.badges => [FoxGo(at(rest.x)), FoxHop(high: 20), const FoxDo(FoxMode.watch, 9)],
      YearScene.type => [FoxGo(at(rest.x)), if (_typeMode != FoxMode.sleep) const FoxHop(high: 14), FoxDo(_typeMode, 9)],
      YearScene.wish => [onGlyph(0), if (last > 0) onGlyph(1), const FoxDo(FoxMode.wave, 2.4), const FoxHop(high: 16), const FoxDo(FoxMode.wave, 9)],
      YearScene.share => const [],
    };
  }

  double _press(double x, FoxActor fox, double left) {
    if (fox.y < ledge) return 0;
    final d = (fox.x - left - x) / (34 * unit);
    final since = struck < 0 ? 9.0 : age - struck;
    final shake = since < 0.7 ? 11 * exp(-since * 6) * cos(since * 20) : 0;
    return (3.4 + shake) * unit * exp(-d * d) * (fox.mode == FoxMode.jump && since > 0.25 ? 0 : 1);
  }

  void paint(Canvas canvas, double left, FoxActor fox, {bool still = false}) {
    final t = still ? 99.0 : age;
    canvas.save();
    canvas.translate(left, ground - ledge);
    switch (page.scene) {
      case YearScene.busiest || YearScene.subjects:
        _paintBlocks(canvas, t, fox, left);
      case YearScene.place:
        _paintDoor(canvas, t);
      case YearScene.badges:
        _paintMedals(canvas, t);
      case YearScene.type:
        _paintType(canvas, t);
      case YearScene.share:
        break;
      default:
        if (page.scene == YearScene.wish) _paintFire(canvas, t);
        _paintFigure(canvas, t, fox, left);
        if (page.scene == YearScene.tickets || page.scene == YearScene.deadlines || page.scene == YearScene.focus) _paintBadgeArt(canvas, t);
    }
    canvas.restore();
  }

  void _paintFigure(Canvas canvas, double t, FoxActor fox, double left) {
    final shove = page.scene == YearScene.hours ? size.width * 0.9 * (1 - Curves.easeOutCubic.transform((t / 1.5).clamp(0.0, 1.0))) : 0.0;
    for (final (i, g) in _glyphs.indexed) {
      final fall = page.scene == YearScene.hours ? 0.0 : _drop(t - 0.1 - i * 0.1);
      if (fall >= 1) continue;
      final press = _press(g.x, fox, left);
      final squash = 1 - press / max(_cap, 1);
      canvas.save();
      canvas.translate(g.x + shove, -fall * (ground + 40));
      canvas.scale(1 + (1 - squash) * 0.4, squash);
      g.text.paint(canvas, Offset(-g.text.width / 2, -g.base));
      canvas.restore();
    }
  }

  void _paintBadgeArt(Canvas canvas, double t) {
    final show = _pop(t - 1.4);
    if (show <= 0) return;
    final last = _glyphs.last;
    final side = 62 * unit;
    final x = min(size.width - side * 0.62, last.x + last.text.width / 2 + side * 0.2);
    canvas.save();
    canvas.translate(x, -side * 0.42);
    canvas.rotate(-0.14 * (2 - show));
    canvas.scale(show);
    paintArt(canvas, switch (page.scene) { YearScene.tickets => 'cards', YearScene.focus => 'clock', _ => 'flag' }, Rect.fromCenter(center: Offset.zero, width: side, height: side));
    canvas.restore();
  }

  void _paintBlocks(Canvas canvas, double t, FoxActor fox, double left) {
    final podium = page.scene == YearScene.subjects;
    final paint = Paint()..isAntiAlias = true;
    for (final (i, b) in _blocks.indexed) {
      final grow = Curves.easeOutBack.transform(((t - i * 0.07) / 0.5).clamp(0.0, 1.0));
      final h = max(0.0, b.height * grow - _press(b.center.dx, fox, left));
      if (h <= 0) continue;
      final strong = i == _tall;
      canvas.drawRRect(RRect.fromLTRBAndCorners(b.left, -h, b.right, 0, topLeft: Radius.circular(10 * unit), topRight: Radius.circular(10 * unit)), paint..color = strong ? tone.accent : Color.lerp(tone.accent, tone.back, 0.18)!);
      final mark = _marks[i];
      final inside = podium || b.height > 40 * unit;
      mark.paint(canvas, Offset(b.center.dx - mark.width / 2, inside ? -h + 12 * unit : -h - mark.height - 2 * unit));
      final day = _days[i];
      day.paint(canvas, Offset(b.center.dx - day.width / 2, 20 * unit));
    }
  }

  void _paintDoor(Canvas canvas, double t) {
    final d = _door;
    final open = Curves.easeInOut.transform(((t - 0.5) / 0.9).clamp(0.0, 1.0)) * 0.3;
    final paint = Paint()..isAntiAlias = true;
    canvas.drawRRect(RRect.fromRectAndCorners(d.inflate(9 * unit).intersect(Rect.fromLTRB(-999, -9999, 9999, 0)), topLeft: Radius.circular(12 * unit), topRight: Radius.circular(12 * unit)), paint..color = Color.lerp(tone.accent, const Color(0xFF000000), pal.dark ? 0.45 : 0.2)!);
    canvas.drawRect(d, paint..color = const Color(0xFFFFD98A));
    canvas.save();
    canvas.translate(d.right, 0);
    canvas.scale(1 - open, 1);
    canvas.translate(-d.right, 0);
    canvas.drawRect(d, paint..color = tone.accent);
    final panel = Rect.fromLTRB(d.left + 16 * unit, d.top + d.height * 0.52, d.right - 16 * unit, -20 * unit);
    canvas.drawRRect(RRect.fromRectAndRadius(panel, Radius.circular(6 * unit)), paint..color = Color.lerp(tone.accent, tone.back, 0.16)!);
    final plate = Rect.fromLTWH(d.left + 12 * unit, d.top + d.height * 0.16, d.width - 24 * unit, 54 * unit);
    canvas.drawRRect(RRect.fromRectAndRadius(plate, Radius.circular(8 * unit)), paint..color = pal.dark ? tone.back : const Color(0xFFFFFFFF));
    final label = _type(page.figure, T.display.copyWith(fontSize: 34 * unit, height: 1, color: pal.dark ? tone.ink : tone.accent), double.infinity);
    final k = min(1.0, (plate.width - 12 * unit) / label.width);
    canvas.save();
    canvas.translate(plate.center.dx, plate.center.dy);
    canvas.scale(k);
    label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
    canvas.restore();
    canvas.drawCircle(Offset(d.left + 14 * unit, d.top + d.height * 0.47), 5 * unit, paint..color = const Color(0xFFF2B33D));
    canvas.restore();
  }

  void _paintMedals(Canvas canvas, double t) {
    final list = page.badges;
    final perRow = list.length <= 3 ? list.length : (list.length / 2).ceil();
    final side = min(size.width * 0.27, (room - foxTop * foxScale * 1.25) / (list.length > 3 ? 2.2 : 1.1));
    final since = struck < 0 ? 9.0 : t - struck;
    for (final (i, b) in list.indexed) {
      final row = i ~/ perRow, col = i % perRow;
      final inRow = row == 0 ? perRow : list.length - perRow;
      final x = size.width / 2 + (col - (inRow - 1) / 2) * side * 1.12;
      final y = -room + ledge + side * (0.5 + row * 1.06);
      final show = _pop(t - 0.2 - i * 0.12);
      if (show <= 0) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(0.05 * sin(t * 2.2 + i) * exp(-max(0.0, t - 4) * 0.8) + (since < 1 ? 0.1 * sin(since * 18 + i) * (1 - since) : 0));
      canvas.scale(show);
      canvas.translate(-side / 2, -side / 2);
      MedalPainter(art: b.art, tier: b.tier, earned: true, progress: 1, pal: pal).paint(canvas, Size.square(side));
      canvas.restore();
    }
  }

  void _paintType(Canvas canvas, double t) {
    final show = _pop(t - 0.5);
    if (show <= 0) return;
    final side = min(170 * unit, room * 0.62);
    canvas.save();
    canvas.translate(size.width * 0.72, -side * 0.7 - 5 * unit * sin(t * 1.6) * exp(-max(0.0, t - 5)));
    canvas.scale(show);
    canvas.drawCircle(Offset.zero, side * 0.56, Paint()..color = tone.band);
    paintArt(canvas, page.art, Rect.fromCenter(center: Offset.zero, width: side * 0.8, height: side * 0.8));
    canvas.restore();
  }

  void _paintFire(Canvas canvas, double t) {
    const colors = [0xFFE0454F, 0xFFF2AE3C, 0xFF35A06B, 0xFF4794E0, 0xFF9A7BE8];
    final paint = Paint()..isAntiAlias = true;
    for (var n = 0; n < 4; n++) {
      final still = t > 90;
      final u = still ? 0.42 : ((t - 0.5 - n * 0.7) / 1.5);
      if (u <= 0 || u >= 1) continue;
      final center = Offset(size.width * const [0.22, 0.78, 0.5, 0.86][n], -room * const [0.86, 0.94, 1.02, 0.7][n]);
      final spread = Curves.easeOutCubic.transform(u) * 62 * unit;
      for (var i = 0; i < 14; i++) {
        final a = i * 2 * pi / 14 + n;
        final far = spread * (i.isEven ? 1 : 0.64);
        canvas.drawCircle(center + Offset(cos(a) * far, sin(a) * far + 26 * unit * u * u), (4.4 - 2.4 * u) * unit, paint..color = Color(colors[(n + i) % 5]).withValues(alpha: (1.6 * (1 - u)).clamp(0.0, 1.0)));
      }
    }
  }
}

final _flakes = [for (var i = 0, r = Random(4); i < 26; i++) (x: r.nextDouble(), y: r.nextDouble(), size: 0.7 + r.nextDouble(), speed: 0.5 + r.nextDouble() * 0.7)];

void paintYearBack(Canvas canvas, Size size, double ground, double unit, YearTone tone, double camera, double time, bool dark) {
  final paint = Paint()..isAntiAlias = true;
  canvas.drawRect(Offset.zero & size, paint..color = tone.back);
  final hill = Color.lerp(tone.back, tone.band, 0.55)!;
  final step = size.width * 0.62;
  final shift = camera * size.width * 0.45;
  for (var i = (shift / step).floor() - 1; i * step - shift < size.width + step; i++) {
    final high = (54 + 30 * sin(i * 2.4)) * unit;
    canvas.drawOval(Rect.fromLTRB(i * step - shift - step * 0.36, ground - high, i * step - shift + step * 1.14, ground + high), paint..color = hill);
  }
  final snow = dark ? const Color(0x38FFFFFF) : const Color(0xFFFFFFFF);
  for (final f in _flakes) {
    final y = (f.y * ground + time * 16 * f.speed * unit) % ground;
    final x = (f.x * size.width + sin(time * 0.6 + f.y * 9) * 9 * unit - camera * size.width * 0.2) % size.width;
    canvas.drawCircle(Offset(x, y), 2.3 * f.size * unit, paint..color = snow);
  }
  canvas.drawRect(Rect.fromLTRB(0, ground - 12 * unit, size.width, size.height), paint..color = tone.band);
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

void paintYearCard(Canvas canvas, YearRecap r, YearGrades g, {bool grades = false, String outfit = '', bool dark = false}) {
  final tone = yearTone(0, dark);
  const w = 1080.0, side = 84.0;
  const ground = 1700.0;
  paintYearBack(canvas, yearCardSize, ground, 2.6, tone, 0.35, 3, dark);
  final type = yearType(r);
  final year = _type('${r.year}', T.display.copyWith(fontSize: 330, height: 1, letterSpacing: -8, color: tone.accent), w);
  year.paint(canvas, const Offset(side - 14, 96));
  var y = 96 + year.height + 14;
  final title = _type(type.title, T.display.copyWith(fontSize: 76, height: 1.12, color: tone.ink), w - side * 2, lines: 2);
  title.paint(canvas, Offset(side, y));
  y += title.height + 18;
  final joke = _type(type.joke, T.heading.copyWith(fontSize: 38, height: 1.32, fontWeight: FontWeight.w500, color: tone.ink), w - side * 2, lines: 3);
  joke.paint(canvas, Offset(side, y));
  y += joke.height + 56;
  const column = (w - side * 2 - 40) / 2;
  for (final (i, f) in yearFacts(r, g, grades: grades).indexed) {
    final at = Offset(side + (i % 2) * (column + 40), y + (i ~/ 2) * 206);
    final value = _type(f.value, T.display.copyWith(fontSize: 104, height: 1, color: tone.accent), column);
    value.paint(canvas, at);
    _type(f.label, T.heading.copyWith(fontSize: 36, height: 1.2, fontWeight: FontWeight.w500, color: tone.ink), column, lines: 2).paint(canvas, at + Offset(0, value.height + 4));
  }
  canvas.save();
  canvas.translate(w - 440, ground + 26 - foxGround * 6.2);
  canvas.scale(6.2);
  paintFox(canvas, FoxLook(mode: FoxMode.wave, time: 1.2, outfit: outfit));
  canvas.restore();
  final name = _type('Мой ДонНТУ', T.heading.copyWith(fontSize: 44, height: 1.2, color: tone.ink), w);
  name.paint(canvas, Offset(side, ground + (1920 - ground) / 2 - name.height / 2 + 8));
}

Future<Uint8List> yearImage(YearRecap r, YearGrades g, {bool grades = false, String outfit = '', bool dark = false}) async {
  final recorder = ui.PictureRecorder();
  paintYearCard(Canvas(recorder), r, g, grades: grades, outfit: outfit, dark: dark);
  final picture = recorder.endRecording();
  final image = await picture.toImage(yearCardSize.width.toInt(), yearCardSize.height.toInt());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

class YearCardPainter extends CustomPainter {
  const YearCardPainter(this.recap, this.marks, {required this.grades, required this.outfit, required this.dark});
  final YearRecap recap;
  final YearGrades marks;
  final bool grades;
  final String outfit;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.06)));
    canvas.scale(size.width / yearCardSize.width);
    paintYearCard(canvas, recap, marks, grades: grades, outfit: outfit, dark: dark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(YearCardPainter old) => old.grades != grades || old.recap != recap || old.outfit != outfit || old.dark != dark;
}
