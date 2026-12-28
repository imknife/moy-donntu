import 'package:flutter/material.dart' hide Badge;

import '../data/app_controller.dart';
import '../domain/badges.dart';
import '../domain/exam_topics.dart';
import '../domain/season.dart';
import 'common.dart';
import 'derived.dart';
import 'fox.dart';
import 'gift_sheet.dart';
import 'icons.dart';
import 'medal.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';
import 'year_entry.dart';

List<Badge> badgesOf(AppController app) {
  final store = app.store;
  final topics = store.topics.value;
  final subjects = {for (final t in topics) t.subject};
  final season = store.season.value;
  return badgesFor(BadgeFacts(
    notes: store.notes.value.length,
    deadlinesDone: store.deadlines.value.where((d) => d.done).length,
    topicsDone: topics.where((t) => t.done).length,
    examsReady: subjects.where((s) => readiness(topicsOf(topics, s)) == 100).length,
    saved: store.prefs.value.saved.length,
    ownLessons: store.own.value.length,
    bestStreak: store.visits.value.best,
    giftsNewYear: season.openedIn(Season.newYear),
    giftsWinter: season.openedIn(Season.winter),
    giftsSpring: season.openedIn(Season.spring),
    found: season.items.length,
    outfits: season.items.where((id) => giftById(id)?.kind == GiftKind.outfit).length,
    pats: season.pats,
  ));
}

Listenable badgeSources(AppController app) => Listenable.merge([app.store.topics, app.store.notes, app.store.deadlines, app.store.prefs, app.store.own, app.store.visits, app.store.season]);

Color tierColor(Pal c, BadgeTier tier) => switch (tier) {
      BadgeTier.common => c.muted,
      BadgeTier.rare => c.link,
      BadgeTier.epic => c.dark ? const Color(0xFFB39CFF) : const Color(0xFF5B3FC4),
      BadgeTier.legendary => c.dark ? const Color(0xFFF0B54A) : const Color(0xFF8A5A00),
    };

int _columns(BuildContext context, int usual) => MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3 ? usual - 1 : usual;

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
      listenable: Listenable.merge([badgeSources(app), app.clock]),
      builder: (context, _) {
        final all = badgesOf(app);
        final list = [for (final b in all) if (_show == 0 || (_show == 1) == b.earned) b]..sort((a, b) => a.earned == b.earned ? b.progress.compareTo(a.progress) : (a.earned ? -1 : 1));
        final study = [for (final b in list) if (!b.seasonal) b];
        final seasonal = [for (final b in list) if (b.seasonal) b];
        final near = ([for (final b in all) if (!b.earned && b.value > 0) b]..sort((a, b) => b.progress.compareTo(a.progress))).firstOrNull;
        return PageScaffold(title: 'Достижения', children: [
          _Summary(earned: all.where((b) => b.earned).length, total: all.length, days: app.store.visits.value.total),
          const YearRow(),
          if (context.pal.pet && app.store.season.value.giftWaits(app.clock.value.today)) ...[const VGap(8), const _GiftRow()],
          if (near != null) ...[const VGap(8), _Nearest(near)],
          const VGap(16),
          SegmentedPill(options: const ['Все', 'Получены', 'Впереди'], value: _show, onChanged: (i) => setState(() => _show = i), height: 36),
          if (list.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: EmptyBox(icon: 'star', title: 'Здесь пока пусто')),
          if (study.isNotEmpty) ...[const SectionLabel('Учёба'), _MedalGrid(study)],
          if (seasonal.isNotEmpty) ...[const SectionLabel('Сезонные'), _MedalGrid(seasonal)],
          SectionLabel('Коллекция · ${app.store.season.value.items.length} из ${seasonGifts.length}'),
          _Collection(owned: {...app.store.season.value.items}),
        ]);
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value);
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: value, minHeight: 8, color: c.link, backgroundColor: c.track));
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.earned, required this.total, required this.days});
  final int earned;
  final int total;
  final int days;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final outfit = context.app.store.season.value.outfitFor(c.season);
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _Fact(value: '$earned из $total', label: 'Получено')),
          Expanded(child: _Fact(value: '$days', label: 'Дней с приложением')),
          if (c.pet) CustomPaint(size: const Size(74, 66), painter: FoxPainter(FoxLook(outfit: outfit))),
        ]),
        const SizedBox(height: 14),
        _Bar(earned / total),
      ]),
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

class _GiftRow extends StatelessWidget {
  const _GiftRow();

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      onTap: () => showGiftSheet(context),
      child: Row(children: [
        const GiftArt('gift', size: 52),
        const SizedBox(width: 14),
        Expanded(child: Text('Подарок дня', style: T.heading.copyWith(color: c.text))),
        AppIcon('chevron', size: 18, color: c.muted),
      ]),
    );
  }
}

class _Nearest extends StatelessWidget {
  const _Nearest(this.badge);
  final Badge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      onTap: () => showBadge(context, badge),
      child: Row(children: [
        Medal(badge, size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ближе всего', style: T.micro.copyWith(color: c.muted)),
            Text(badge.title, style: T.heading.copyWith(color: c.text)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _Bar(badge.progress)),
              const SizedBox(width: 12),
              Text('${badge.value} из ${badge.target}', style: T.captionSemi.copyWith(color: c.text)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _MedalGrid extends StatelessWidget {
  const _MedalGrid(this.badges);
  final List<Badge> badges;

  @override
  Widget build(BuildContext context) {
    final columns = _columns(context, 3);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
      child: Column(children: [
        for (var i = 0; i < badges.length; i += columns)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = i; k < i + columns; k++) Expanded(child: k < badges.length ? _MedalTile(badges[k]) : const SizedBox.shrink()),
          ]),
      ]),
    );
  }
}

class _MedalTile extends StatelessWidget {
  const _MedalTile(this.badge);
  final Badge badge;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: '${badge.title}, ${badge.earned ? 'получено' : '${badge.value} из ${badge.target}'}',
      onTap: () => showBadge(context, badge),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
        child: Column(children: [
          Medal(badge, size: 84),
          const SizedBox(height: 8),
          Text(badge.title, textAlign: TextAlign.center, style: T.captionSemi.copyWith(color: c.text)),
          const SizedBox(height: 2),
          Text(badge.earned ? badgeTierLabel[badge.tier]! : '${badge.value} из ${badge.target}', textAlign: TextAlign.center, style: T.micro.copyWith(color: badge.earned ? tierColor(c, badge.tier) : c.muted)),
        ]),
      ),
    );
  }
}

Future<void> showBadge(BuildContext context, Badge badge) => showAppSheet<void>(
      context,
      title: badge.title,
      subtitle: '${badgeTierLabel[badge.tier]} · ${badge.earned ? 'получено' : 'ещё не получено'}',
      builder: (ctx) {
        final c = ctx.pal;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          decoration: surfaceDecoration(c, 18),
          child: Column(children: [
            _Arrival(child: Medal(badge, size: 168)),
            const SizedBox(height: 24),
            Text(badge.goal, textAlign: TextAlign.center, style: T.heading.copyWith(color: c.text)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _Bar(badge.progress)),
              const SizedBox(width: 12),
              Text('${badge.value.clamp(0, badge.target)} из ${badge.target}', style: T.captionSemi.copyWith(color: c.text)),
            ]),
          ]),
        );
      },
    );

class _Arrival extends StatelessWidget {
  const _Arrival({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0.7, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
        child: child,
      );
}

class _Collection extends StatelessWidget {
  const _Collection({required this.owned});
  final Set<String> owned;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final season in const [Season.newYear, Season.winter, Season.spring]) ...[
          if (season != Season.newYear) const SizedBox(height: 14),
          Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(seasonTitle[season]!, style: T.captionSemi.copyWith(color: c.text))),
          LayoutBuilder(builder: (context, box) {
            const gap = 8.0;
            final count = (box.maxWidth / 66).floor().clamp(4, 9);
            final size = (box.maxWidth - gap * (count - 1)) / count;
            return Wrap(spacing: gap, runSpacing: gap, children: [
              for (final g in seasonGifts)
                if (g.season == season)
                  Tap(
                    label: owned.contains(g.id) ? g.title : 'Ещё не найдено, ${seasonTitle[season]}',
                    onTap: () => showGiftCard(context, g),
                    child: GiftArt(g.id, size: size, found: owned.contains(g.id)),
                  ),
            ]);
          }),
        ],
      ]),
    );
  }
}
