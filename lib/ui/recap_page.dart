import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/app_controller.dart';
import '../domain/campus_places.dart';
import '../domain/semester_recap.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'icons.dart';
import 'results_page.dart';
import 'scope.dart';
import 'theme.dart';

typedef RecapSlide = ({String over, String figure, String under, List<(String, String)> facts});

SemesterRecap recapOf(AppController app) {
  final model = app.model.value!;
  final now = app.clock.value;
  return semesterRecap(
    items: model.items,
    semesterStart: model.pkg.semesterStart,
    today: now.today,
    minute: now.minute,
    marks: app.store.marks.value,
    topics: app.store.topics.value,
    study: app.store.study.value,
    results: resultRows(model, app.store.results.value, now.today),
  );
}

List<RecapSlide> recapSlides(SemesterRecap r, Map<String, String> names) => [
      (
        over: 'За семестр',
        figure: '${r.pairs}',
        under: plural(r.pairs, 'пара', 'пары', 'пар'),
        facts: [('${(r.minutes / 60).round()} ч', 'в аудиториях'), ('${r.days}', plural(r.days, 'учебный день', 'учебных дня', 'учебных дней'))],
      ),
      (
        over: 'Чаще всего',
        figure: '${r.subjectPairs}',
        under: r.subject,
        facts: [if (r.teacher.isNotEmpty) ('${r.teacherPairs}', names[r.teacher] ?? r.teacher), if (r.room.isNotEmpty) ('${r.roomPairs}', 'в аудитории ${r.room}')],
      ),
      if (r.busiest != null)
        (
          over: 'Самый плотный день',
          figure: '${r.busiestPairs}',
          under: '${plural(r.busiestPairs, 'пара', 'пары', 'пар')}, ${formatDayDate(r.busiest!)}',
          facts: [if (r.early > 0) ('${r.early}', plural(r.early, 'раз к первой паре', 'раза к первой паре', 'раз к первой паре')), if (r.walked > 0) (kilometers(r.walked), 'между корпусами')],
        ),
      if (r.average != null || r.credits > 0 || r.tickets > 0 || r.studied > 0 || r.attended + r.missed > 0)
        (
          over: r.average != null ? 'Средний балл' : 'Сделано',
          figure: r.average != null ? averageLabel(r.average!) : (r.credits > 0 ? '${r.credits}' : (r.tickets > 0 ? '${r.tickets}' : '${r.attended}')),
          under: r.average != null ? 'за сессию' : (r.credits > 0 ? plural(r.credits, 'зачёт сдан', 'зачёта сдано', 'зачётов сдано') : (r.tickets > 0 ? plural(r.tickets, 'билет выучен', 'билета выучено', 'билетов выучено') : 'отмечено на парах')),
          facts: [
            if (r.average != null && r.credits > 0) ('${r.credits}', plural(r.credits, 'зачёт', 'зачёта', 'зачётов')),
            if (r.tickets > 0 && (r.average != null || r.credits > 0)) ('${r.tickets}', plural(r.tickets, 'билет выучен', 'билета выучено', 'билетов выучено')),
            if (r.studied > 0) (formatDuration(r.studied), 'подготовки'),
            if (r.missed > 0) ('${r.missed}', plural(r.missed, 'пропуск', 'пропуска', 'пропусков')),
          ],
        ),
    ];

class RecapPage extends StatefulWidget {
  const RecapPage({super.key});

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> {
  final PageController _pages = PageController(viewportFraction: 0.92);
  final List<GlobalKey> _keys = List.generate(4, (_) => GlobalKey());
  int _at = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    final app = context.app;
    try {
      final boundary = _keys[_at].currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await app.sharing.files([(name: 'semestr-${_at + 1}.png', mime: 'image/png', bytes: data!.buffer.asUint8List())]);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось поделиться');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final model = app.model.value;
    final recap = model == null ? null : recapOf(app);
    if (recap == null || recap.empty) {
      return const PageScaffold(title: 'Мой семестр', children: [EmptyBox(icon: 'result', title: 'Пар ещё не было')]);
    }
    final slides = recapSlides(recap, app.names);
    return PageScaffold(
      title: 'Мой семестр',
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      children: [
        AspectRatio(
          aspectRatio: 0.72,
          child: PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _at = i),
            children: [
              for (final (i, s) in slides.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: RepaintBoundary(key: _keys[i], child: _Slide(slide: s, index: i, group: model!.pkg.code)),
                ),
            ],
          ),
        ),
        const VGap(14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < slides.length; i++) Container(width: i == _at ? 18 : 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 3), decoration: BoxDecoration(color: i == _at ? c.link : c.axis, borderRadius: BorderRadius.circular(3))),
        ]),
        const VGap(14),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: PrimaryButton(label: 'Поделиться', onTap: _share)),
      ],
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required this.slide, required this.index, required this.group});
  final RecapSlide slide;
  final int index;
  final String group;

  static const _tones = [Color(0xFF1D3FBF), Color(0xFF0B5D4B), Color(0xFF8A2F1B), Color(0xFF4A2A86)];
  static const _ink = Color(0xFFFFFFFF);
  static const _soft = Color(0xFFE4E8F4);

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: _tones[index % _tones.length], borderRadius: BorderRadius.circular(28)),
        child: CustomPaint(
          painter: _Arcs(index),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: MediaQuery.withNoTextScaling(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(slide.over, style: T.heading.copyWith(color: _soft))),
                  Text(group, style: T.captionSemi.copyWith(color: _soft)),
                ]),
                const Spacer(),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(slide.figure, style: T.display.copyWith(color: _ink, fontSize: 132, height: 1, letterSpacing: -5))),
                const SizedBox(height: 10),
                Text(slide.under, maxLines: 4, overflow: TextOverflow.ellipsis, style: T.lessonTitle.copyWith(color: _ink)),
                const SizedBox(height: 22),
                for (final (value, label) in slide.facts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text(value, style: T.heading.copyWith(color: _ink)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: _soft))),
                    ]),
                  ),
                const SizedBox(height: 14),
                Row(children: [
                  const AppIcon('result', size: 16, color: _soft),
                  const SizedBox(width: 6),
                  Text('Мой ДонНТУ', style: T.captionSemi.copyWith(color: _soft)),
                ]),
              ]),
            ),
          ),
        ),
      );
}

class _Arcs extends CustomPainter {
  const _Arcs(this.index);
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26
      ..color = const Color(0x1FFFFFFF);
    final center = Offset(index.isEven ? size.width : size.width * 0.86, size.height * (index.isEven ? 0.16 : 0.3));
    for (var r = 60.0; r < size.width * 0.9; r += 58) {
      canvas.drawCircle(center, r, pen);
    }
  }

  @override
  bool shouldRepaint(_Arcs old) => old.index != index;
}
