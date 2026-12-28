import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/year_recap.dart';
import 'badges_page.dart' show badgesOf;
import 'derived.dart';
import 'fox.dart';
import 'icons.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';
import 'year_art.dart';

YearRecap yearRecapOf(AppController app) {
  final store = app.store;
  final (:today, :minute) = app.clock.value;
  final year = recapYear(today);
  final model = store.prefs.value.activeTeacher.isEmpty ? app.model.value : null;
  final live = yearRecap(
    year: year,
    today: today,
    minute: minute,
    items: model?.items,
    semesterStart: model?.pkg.semesterStart,
    marks: store.marks.value,
    topics: store.topics.value,
    deadlines: store.deadlines.value,
    study: store.study.value,
    notes: store.notes.value,
    visits: store.visits.value,
    badges: [for (final b in badgesOf(app)) if (b.earned) b.id],
  );
  if (year < firstRecapYear || (!recapSeason(today) && live.pairs == 0)) return store.years.value.saved[year] ?? YearRecap(year: year);
  return store.years.value.pick(live, today);
}

Listenable _sources(AppController app) => Listenable.merge([app.clock, app.store.years, app.model, app.store.topics, app.store.deadlines, app.store.study]);

void keepYear(AppController app, YearRecap recap) {
  if (!recap.empty && app.store.years.value.saved[recap.year]?.pairs != recap.pairs) app.store.setYears(app.store.years.value.keep(recap));
}

class YearCard extends StatelessWidget {
  const YearCard({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: _sources(app),
      builder: (context, _) {
        final today = app.clock.value.today;
        final year = recapYear(today);
        if (!recapSeason(today) || app.store.years.value.hidden == year) return const SizedBox.shrink();
        final recap = yearRecapOf(app);
        if (recap.empty) return const SizedBox.shrink();
        if (!app.store.years.value.saved.containsKey(year)) WidgetsBinding.instance.addPostFrameCallback((_) => keepYear(app, recap));
        return Padding(
          padding: const EdgeInsets.only(top: 18),
          child: Stack(children: [
            Tap(
              label: 'Итоги $year',
              onTap: () => context.open('year'),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(cardRadius(context.pal, 18)),
                child: CustomPaint(
                  painter: _CardWorld(app.store.season.value.outfitFor(context.pal.season)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 124),
                    padding: const EdgeInsets.fromLTRB(16, 14, 52, 46),
                    alignment: Alignment.topLeft,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('Итоги $year', style: T.lessonTitle.copyWith(fontSize: 22, height: 28 / 22, color: yearAccent)),
                      Text('Твой год в ДонНТУ', style: T.body.copyWith(color: yearInk)),
                    ]),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: Tap(
                label: 'Скрыть итоги',
                onTap: () => app.store.setYears(app.store.years.value.keep(recap).hide(year)),
                child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 18, color: yearInk))),
              ),
            ),
          ]),
        );
      },
    );
  }
}

class YearRow extends StatelessWidget {
  const YearRow({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ListenableBuilder(
      listenable: _sources(app),
      builder: (context, _) {
        final recap = yearRecapOf(app);
        if (recap.empty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SurfaceCard(
            padding: const EdgeInsets.all(16),
            onTap: () => context.open('year'),
            child: Row(children: [
              ExcludeSemantics(child: CustomPaint(size: const Size(62, 52), painter: FoxPainter(FoxLook(mode: FoxMode.wave, time: 1.2, outfit: app.store.season.value.outfitFor(c.season))))),
              const SizedBox(width: 14),
              Expanded(child: Text('Итоги ${recap.year}', style: T.heading.copyWith(color: c.text))),
              AppIcon('chevron', size: 18, color: c.muted),
            ]),
          ),
        );
      },
    );
  }
}

class _CardWorld extends CustomPainter {
  const _CardWorld(this.outfit);
  final String outfit;

  @override
  void paint(Canvas canvas, Size size) {
    final ground = size.height - 15;
    paintYearWorld(canvas, size, ground, 0.44, 0.35, 0.3, 4, moon: false, campus: false);
    canvas.save();
    canvas.translate(size.width - 128, ground + 1 - foxGround * 1.05);
    canvas.scale(1.05);
    paintFox(canvas, FoxLook(mode: FoxMode.sit, time: 1.2, outfit: outfit));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CardWorld old) => old.outfit != outfit;
}
