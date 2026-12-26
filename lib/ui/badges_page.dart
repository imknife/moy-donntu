import 'package:flutter/material.dart' hide Badge;

import '../data/app_controller.dart';
import '../domain/badges.dart';
import '../domain/exam_topics.dart';
import 'common.dart';
import 'icons.dart';
import 'scope.dart';
import 'theme.dart';
import 'widgets.dart';

List<Badge> badgesOf(AppController app) {
  final store = app.store;
  final topics = store.topics.value;
  final subjects = {for (final t in topics) t.subject};
  return badgesFor(BadgeFacts(
    notes: store.notes.value.length,
    deadlinesDone: store.deadlines.value.where((d) => d.done).length,
    topicsDone: topics.where((t) => t.done).length,
    examsReady: subjects.where((s) => readiness(topicsOf(topics, s)) == 100).length,
    saved: store.prefs.value.saved.length,
    ownLessons: store.own.value.length,
    bestStreak: store.visits.value.best,
  ));
}

Listenable badgeSources(AppController app) => Listenable.merge([app.store.topics, app.store.notes, app.store.deadlines, app.store.prefs, app.store.own, app.store.visits]);

Color tierColor(Pal c, BadgeTier tier) => switch (tier) {
      BadgeTier.common => c.muted,
      BadgeTier.rare => c.link,
      BadgeTier.epic => c.dark ? const Color(0xFFB39CFF) : const Color(0xFF5B3FC4),
      BadgeTier.legendary => c.dark ? const Color(0xFFF0B54A) : const Color(0xFF8A5A00),
    };

class BadgesPage extends StatefulWidget {
  const BadgesPage({super.key});

  @override
  State<BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<BadgesPage> {
  int _show = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: badgeSources(app),
      builder: (context, _) {
        final c = context.pal;
        final all = badgesOf(app);
        final list = [for (final b in all) if (_show == 0 || (_show == 1) == b.earned) b]..sort((a, b) => a.earned == b.earned ? b.progress.compareTo(a.progress) : (a.earned ? -1 : 1));
        final streak = app.store.visits.value.streak;
        return PageScaffold(title: 'Достижения', children: [
          SurfaceCard(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Expanded(child: _Fact(value: '${all.where((b) => b.earned).length} из ${all.length}', label: 'Получено')),
              Expanded(child: _Fact(value: '$streak', label: 'Дней подряд')),
            ]),
          ),
          const VGap(8),
          SegmentedPill(options: const ['Все', 'Получены', 'Впереди'], value: _show, onChanged: (i) => setState(() => _show = i), height: 36),
          const VGap(8),
          if (list.isEmpty)
            const EmptyBox(icon: 'star', title: 'Здесь пока пусто')
          else
            for (final b in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SurfaceCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: b.earned ? tierColor(c, b.tier) : c.background, borderRadius: rounded(14)),
                      child: AppIcon(b.icon, size: 22, color: b.earned ? c.surface : c.muted),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(b.title, style: T.subject.copyWith(color: c.text)),
                        Text(b.goal, style: T.caption.copyWith(color: c.muted)),
                        Text(badgeTierLabel[b.tier]!, style: T.microSemi.copyWith(color: tierColor(c, b.tier))),
                      ]),
                    ),
                    if (!b.earned) Padding(padding: const EdgeInsets.only(left: 8), child: Text('${b.value}/${b.target}', style: T.captionSemi.copyWith(color: c.muted))),
                  ]),
                ),
              ),
        ]);
      },
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, maxLines: 1, style: T.lessonTitle.copyWith(color: c.text))),
      Text(label, style: T.caption.copyWith(color: c.muted)),
    ]);
  }
}
