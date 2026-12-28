import 'dart:math';

import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/session_items.dart';
import '../domain/attendance.dart';
import '../domain/season.dart';
import '../domain/time_utils.dart';
import 'art.dart';
import 'fox.dart';
import 'motion.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';

StudyFacts studyFactsOf(AppController app) {
  final store = app.store;
  final model = store.prefs.value.activeTeacher.isEmpty ? app.model.value : null;
  final (:today, :minute) = app.clock.value;
  final exam = model == null ? null : upcomingSession(model, today, minute).where((x) => x.lesson.lesson.kind == 'exam').firstOrNull;
  return StudyFacts(
    examIn: exam == null ? null : daysBetween(today, exam.date),
    examSubject: exam?.lesson.lesson.subject ?? '',
    pairsBehind: model == null ? 0 : pastLessons(items: model.items, semesterStart: model.pkg.semesterStart, today: today, minute: minute).length,
    deadlinesDone: store.deadlines.value.where((d) => d.done).length,
    topicsDone: store.topics.value.where((t) => t.done).length,
    notes: store.notes.value.length,
    days: store.visits.value.total,
  );
}

Future<void> showGiftSheet(BuildContext context) {
  final app = context.app;
  final today = app.clock.value.today;
  final before = app.store.season.value;
  if (!before.giftWaits(today)) return Future.value();
  final season = seasonOn(today);
  final gift = before.nextGift(season);
  final fact = factOfDay(studyFactsOf(app), today);
  app.store.setSeason((log) => log.open(today));
  return showAppSheet<void>(context, title: gift?.title ?? 'Подарок дня', builder: (ctx) => _GiftBody(app: app, gift: gift, fact: fact, season: season));
}

Future<void> showGiftCard(BuildContext context, SeasonGift gift) {
  final app = context.app;
  final owned = app.store.season.value.items.contains(gift.id);
  final season = seasonOn(app.clock.value.today);
  final when = switch (gift.season) {
    Season.newYear => '15 декабря – 14 января',
    Season.winter => '15 января – 28 февраля',
    _ => '1 марта – 31 мая',
  };
  return showAppSheet<void>(
    context,
    title: owned ? gift.title : 'Ещё не найдено',
    subtitle: owned ? '${giftKindLabel[gift.kind]} · ${seasonTitle[gift.season]}' : '${seasonTitle[gift.season]} · $when',
    builder: (ctx) => Column(children: [
      GiftArt(gift.id, size: 168, found: owned),
      const SizedBox(height: 20),
      if (owned) GiftAction(app: app, gift: gift, season: season),
    ]),
  );
}

class GiftArt extends StatelessWidget {
  const GiftArt(this.id, {super.key, this.size = 56, this.found = true});
  final String id;
  final double size;
  final bool found;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: found ? artPlate(c) : c.background, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Art(id, size: size * 0.7, mask: found ? null : c.track),
    );
  }
}

Color artPlate(Pal c) => c.dark ? const Color(0xFF3B4C61) : const Color(0xFFEAF2F9);

class GiftAction extends StatelessWidget {
  const GiftAction({super.key, required this.app, required this.gift, required this.season});
  final AppController app;
  final SeasonGift gift;
  final Season season;

  @override
  Widget build(BuildContext context) {
    final store = app.store;
    void close(VoidCallback change) {
      change();
      Navigator.of(context).pop();
    }

    switch (gift.kind) {
      case GiftKind.outfit when season != Season.none:
        final worn = store.season.value.outfitFor(season) == gift.id;
        return SheetButton(label: worn ? 'Снять' : 'Надеть на лисёнка', onTap: () => close(() => store.setSeason((log) => log.wear(worn ? '' : gift.id, season))));
      case GiftKind.color:
        final on = store.prefs.value.accent == gift.accent && store.prefs.value.accent2 == gift.accent2;
        return SheetButton(label: on ? 'Вернуть обычный цвет' : 'Включить этот цвет', onTap: () => close(() => store.setPrefs((p) => p.copyWith(accent: on ? 0 : gift.accent, accent2: on ? 0 : gift.accent2, twoAccents: true))));
      default:
        return const SizedBox.shrink();
    }
  }
}

class _GiftBody extends StatefulWidget {
  const _GiftBody({required this.app, required this.gift, required this.fact, required this.season});
  final AppController app;
  final SeasonGift? gift;
  final GiftFact fact;
  final Season season;

  @override
  State<_GiftBody> createState() => _GiftBodyState();
}

class _GiftBodyState extends State<_GiftBody> with SingleTickerProviderStateMixin {
  late final AnimationController _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_open.value > 0 || _open.isAnimating) return;
    context.motionEnabled ? _open.forward() : _open.value = 1;
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final gift = widget.gift;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (gift != null) Text('${giftKindLabel[gift.kind]} · ${seasonTitle[gift.season]}', style: T.caption.copyWith(color: c.muted)),
      const SizedBox(height: 8),
      Container(
        height: 224,
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.skyTop, c.surface]), borderRadius: BorderRadius.circular(24)),
        child: CustomPaint(painter: _GiftPainter(_open, gift?.id, widget.season, widget.app.store.season.value.outfitFor(widget.season))),
      ),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: surfaceDecoration(c, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.fact.value, style: T.lessonTitle.copyWith(color: c.link)),
          Text(widget.fact.label, style: T.body.copyWith(color: c.text)),
        ]),
      ),
      if (gift != null && gift.kind != GiftKind.toy) ...[const SizedBox(height: 16), GiftAction(app: widget.app, gift: gift, season: widget.season)],
      const SizedBox(height: 8),
    ]);
  }
}

class _GiftPainter extends CustomPainter {
  _GiftPainter(this.open, this.item, this.season, this.outfit) : super(repaint: open);
  final Animation<double> open;
  final String? item;
  final Season season;
  final String outfit;

  static const _confetti = [0xFFE0454F, 0xFFF2AE3C, 0xFF35A06B, 0xFF4794E0, 0xFFB79CF0];

  @override
  void paint(Canvas canvas, Size size) {
    final t = open.value;
    final center = Offset(size.width / 2, size.height * 0.56);
    final shake = t < 0.34 ? sin(t / 0.34 * 5 * pi) * 0.07 * (t / 0.34) : 0.0;
    final pop = Curves.easeOutBack.transform(((t - 0.34) / 0.36).clamp(0.0, 1.0));
    final burst = Curves.easeOutCubic.transform(((t - 0.34) / 0.66).clamp(0.0, 1.0));
    if (burst > 0) _burst(canvas, center, burst, size);
    if (pop < 1) {
      canvas.save();
      canvas.translate(center.dx, center.dy + 44);
      canvas.rotate(shake);
      canvas.scale((1 - pop).clamp(0.0, 1.0));
      paintArt(canvas, 'gift', const Rect.fromLTWH(-52, -100, 104, 104));
      canvas.restore();
    }
    if (pop > 0) {
      canvas.save();
      canvas.translate(center.dx, center.dy - 10);
      canvas.scale(pop);
      final id = item;
      if (id != null) {
        paintArt(canvas, id, const Rect.fromLTWH(-62, -62, 124, 124));
      } else {
        canvas.scale(2.4);
        canvas.translate(-31, -30);
        paintFox(canvas, FoxLook(outfit: outfit));
      }
      canvas.restore();
    }
  }

  void _burst(Canvas canvas, Offset center, double t, Size size) {
    final r = Random(3);
    final paint = Paint();
    for (var i = 0; i < 26; i++) {
      final a = i / 26 * 2 * pi + r.nextDouble() * 0.3;
      final reach = 84 + r.nextDouble() * 70;
      final at = center + Offset(cos(a) * reach * t * 1.15, sin(a) * reach * t * 0.72 + 14 * t * t - 12);
      paint.color = Color(_confetti[i % _confetti.length]).withValues(alpha: 1 - 0.35 * t);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(a + t * 3);
      if (i.isEven) {
        canvas.drawCircle(Offset.zero, 2.6, paint);
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 8, height: 4), const Radius.circular(1.4)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GiftPainter old) => old.item != item || old.outfit != outfit;
}
