import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../data/session_items.dart';
import '../domain/attendance.dart';
import '../domain/deadline.dart';
import '../domain/models.dart';
import '../domain/notices.dart';
import '../domain/now_card.dart';
import '../domain/planned.dart' show sessionKinds;
import '../domain/schedule.dart';
import '../domain/season.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import 'art.dart';
import 'day_chips.dart' show DayDots;
import 'motion.dart';
import 'week_slide.dart';
import 'attendance_page.dart';
import 'common.dart';
import 'deadline_sheet.dart';
import 'deadlines_page.dart';
import 'quick_actions.dart';
import 'derived.dart';
import 'exam_day.dart';
import 'fox.dart';
import 'gift_sheet.dart';
import 'icon_pad.dart';
import 'icons.dart';
import 'lesson_card.dart';
import 'lesson_route.dart';
import 'notices_page.dart';
import 'results_page.dart';
import 'scope.dart';
import 'season_sky.dart';
import 'session_page.dart';
import 'settings_group.dart';
import 'theme.dart';
import 'widgets.dart' show scaled;
import 'type_settings.dart';
import 'year_entry.dart';

class OverviewTab extends StatefulWidget {
  const OverviewTab({super.key});

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  final ValueNotifier<DateTime?> _day = ValueNotifier(null);
  final ValueNotifier<double> _scrolled = ValueNotifier(0);
  final ValueNotifier<bool> _front = ValueNotifier(false);
  ValueNotifier<int>? _tab;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tab != null) return;
    _tab = context.app.tab..addListener(_switched);
    _switched();
  }

  void _switched() => _front.value = _tab!.value == 0;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) _scrolled.value = notification.metrics.pixels;
    return false;
  }

  @override
  void dispose() {
    _tab?.removeListener(_switched);
    _scrolled.dispose();
    _front.dispose();
    _day.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.app;
    final body = SafeArea(
      bottom: false,
      child: Derived<(ScheduleModel?, ({DateTime today, int minute}), int)>(
        listenable: Listenable.merge([c.model, c.teacherModel, c.clock, c.store.notes, c.store.deadlines, c.store.topics, c.store.results, c.store.marks, c.store.subjects, c.store.prefs, c.store.selection, c.features, c.brand, c.session, c.auth.student, _day, settlingDeadlines]),
        read: () => (_source(c), c.clock.value, c.store.notes.value.length + Object.hash(c.store.deadlines.value, c.store.topics.value, c.store.results.value, c.store.marks.value, c.store.subjects.value) + c.store.prefs.value.hashCode + c.store.selection.value.hashCode + c.features.value.hashCode + c.brand.value.hashCode + (c.session.value == null ? 0 : 1) + c.auth.student.value.hashCode + (_day.value?.millisecondsSinceEpoch ?? 0) + Object.hashAll([for (final d in c.store.deadlines.value) settlingDeadlines.contains(d.id)])),
        builder: (context, _) => _content(context),
      ),
    );
    return Stack(children: [
      if (context.pal.season != Season.none) Positioned.fill(child: SeasonSky(shift: _scrolled, shown: _front)),
      Positioned.fill(key: const ValueKey('overview'), child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: body)),
    ]);
  }

  ScheduleModel? _source(AppController c) => c.store.prefs.value.activeTeacher.isNotEmpty ? c.teacherModel.value : c.model.value;

  Widget _content(BuildContext context) {
    final app = context.app;
    final pal = context.pal;
    final teacher = app.store.prefs.value.activeTeacher.isNotEmpty;
    final model = _source(app);
    final today = app.clock.value.today;
    final minute = app.clock.value.minute;
    final sel = app.store.selection.value;
    final picked = _day.value;
    final shown = picked ?? today;
    final onToday = sameDay(shown, today);
    final items = model?.items(today) ?? const <DayLesson>[];
    final holiday = model == null ? null : dayOff(model.pkg, today);
    final session = model == null ? const <SessionItem>[] : [for (final x in upcomingSession(model, today, minute)) if (daysBetween(today, x.date) <= 45 && (x.lesson.lesson.kind != 'consultation' || !sameDay(x.date, today))) x];
    final exam = session.where((x) => x.lesson.lesson.kind != 'consultation').firstOrNull;
    final studying = items.any((x) => !sessionKinds.contains(x.lesson.kind));
    final near = exam != null && daysBetween(today, exam.date) <= 1;
    final hero = exam != null && onToday && (near || !studying);
    final routine = items.any((x) => x.lesson.kind != 'exam' && x.lesson.kind != 'credit');
    final rest = [for (final x in session) if (!hero || !identical(x.lesson, exam.lesson)) x];
    final waiting = model == null || teacher ? const <SessionItem>[] : _waiting(app, model, today, minute);
    final card = model == null ? null : nowCardModel(items: items, minute: minute.toDouble(), today: true, dayOffName: holiday);
    final after = card == null ? null : _lessonAfter(card, items);
    final changes = model == null || teacher ? const <LessonChange>[] : visibleChanges(model.pkg, app.clock.now(), model.subgroup);
    final deadlines = app.store.deadlines.value;
    final openList = [for (final d in deadlines) if (d.done == settlingDeadlines.contains(d.id)) d.copyWith(done: false)]..sort(deadlineOrder);
    final actual = {for (final d in deadlines) d.id: d};
    final active = deadlines.where((d) => !d.done).length;
    final overdue = overdueDeadlines(deadlines, today, minute);
    Widget action(String label, String icon, String route) => Tap(
          label: label,
          onTap: () => context.open(route),
          child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(icon, size: 22, color: pal.text))),
        );
    return RefreshIndicator(
      onRefresh: app.refreshAll,
      color: pal.link,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (pal.season == Season.newYear) const SizedBox(height: garlandRoom),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _DateBlock(date: today))),
              Transform.translate(offset: const Offset(11, 0), child: Row(children: [const GiftButton(), action('Поиск', 'search', 'search'), const NoticeBell()])),
            ],
          ),
          if (sel.group.isEmpty && !teacher) Padding(padding: const EdgeInsets.only(top: 12), child: PrimaryButton(label: 'Выбрать группу', onTap: () => context.open('groups'))),
          if (model != null) ...[
            const SizedBox(height: 12),
            _DayStrip(model: model, today: today, selected: shown, onSelect: (d) => _day.value = sameDay(d, today) ? null : d),
          ],
          if (hero) ...[const SizedBox(height: 12), if (near && !teacher) ExamDayCard(item: exam, today: today, minute: minute) else SessionHero(item: exam, today: today, study: true)],
          if (waiting.isNotEmpty) ...[
            const _Label('Как прошло'),
            _Island(children: [
              for (final x in waiting.take(3))
                _MoreRow(icon: 'result', title: x.lesson.lesson.subject, detail: 'Записать ${x.lesson.lesson.kind == 'credit' ? 'зачёт' : 'оценку'}', onTap: () => askResult(context, subject: x.lesson.lesson.subject, kind: x.lesson.lesson.kind)),
            ]),
          ],
          if (model != null && card != null && onToday && (exam == null || routine)) ...[
            const SizedBox(height: 12),
            NowCard(model: card, date: today, group: sel.group, subgroup: sel.subgroup, names: app.names, teacher: teacher),
            if (after != null) ...[
              const _Label('Дальше'),
              _Island(children: [_NextRow(lesson: after, date: today, group: sel.group, subgroup: sel.subgroup, teacher: teacher)]),
            ],
          ],
          if (model != null && !onToday) Arrive(key: ValueKey(shown), child: _DayList(model: model, date: shown, group: sel.group, subgroup: sel.subgroup, teacher: teacher)),
          if (rest.isNotEmpty) ...[
            _Label('Сессия', action: 'Вся', onAction: () => context.open('session')),
            _Island(children: [for (final x in rest.take(3)) _SessionRow(item: x)]),
          ],
          const _Label('Дедлайны'),
          _Island(children: [
            if (openList.isEmpty)
              _MoreRow(icon: 'deadline', title: 'Дедлайнов нет', detail: 'Добавить срок сдачи', onTap: () => showDeadlineSheet(context))
            else ...[
              for (final d in openList.take(3)) DeadlineRow(key: ValueKey(d.id), item: actual[d.id]!, today: today, minute: minute),
              _MoreRow(
                icon: 'deadline',
                title: 'Все дедлайны',
                detail: '$active ${plural(active, 'активный', 'активных', 'активных')}${overdue > 0 ? ' · просрочено $overdue' : ''}',
                onTap: () => context.open('deadlines'),
              ),
            ],
          ]),
          if (model != null && !teacher) ...[
            const _Label('Посещение'),
            _Island(children: [_MoreRow(icon: 'check', title: 'Мои пропуски', count: missesOf(app).total, counted: missesLabel, onTap: () => context.open('attendance'))]),
          ],
          if (!teacher) const YearCard(),
          _Label('Быстрые действия', action: 'Изменить', onAction: () => showQuickEditor(context)),
          const QuickActions(),
          if (changes.isNotEmpty) ...[
            const _Label('Изменения'),
            _Island(children: [for (final ch in changes.take(3)) _ChangeRow(change: ch, onTap: () => context.open('changes'))]),
          ],
        ],
      ),
    );
  }

  List<SessionItem> _waiting(AppController app, ScheduleModel model, DateTime today, int minute) {
    final known = {for (final r in app.store.results.value) r.id: r};
    return [
      for (final x in sessionItems(model))
        if (x.lesson.lesson.kind != 'consultation' && recentlyPassed(x.date, today) && lessonOver(x.date, x.lesson, today, minute) && !(known['${x.lesson.lesson.kind}|${x.lesson.lesson.subject}']?.covers(ymd(x.date)) ?? false)) x,
    ];
  }

  DayLesson? _lessonAfter(NowCardModel card, List<DayLesson> items) {
    if (card.kind == NowCardKind.live) return card.nextLesson;
    final lesson = card.lesson;
    if (lesson == null) return null;
    final index = items.indexOf(lesson);
    for (var i = index + 1; i < items.length; i++) {
      if (items[i].num != lesson.num) return items[i];
    }
    return null;
  }

}

class GiftButton extends StatelessWidget {
  const GiftButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    if (!context.pal.pet) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.season, app.clock]),
      builder: (context, _) => app.store.season.value.giftWaits(app.clock.value.today)
          ? Tap(label: 'Подарок дня', onTap: () => showGiftSheet(context), child: const SizedBox(width: 44, height: 44, child: Center(child: Art('gift', size: 30))))
          : const SizedBox.shrink(),
    );
  }
}

class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.model, required this.today, required this.selected, required this.onSelect});
  final ScheduleModel model;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final shape = BorderRadius.circular(14);
    Widget card(Color color, {Color edge = Colors.transparent}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: shape, border: Border.all(color: edge)), child: const SizedBox.expand()),
        );
    return LayoutBuilder(
      builder: (context, box) => SizedOverflowRow(
        width: box.maxWidth + 6,
        child: WeekSlide(
          selected: selected,
          under: (context, day) => card(c.surface, edge: sameDay(day, today) && !sameDay(day, selected) ? c.link : Colors.transparent),
          plate: card(c.dayOn),
          cell: (context, day, glow) {
            final sel = glow > 0.5;
            final isToday = sameDay(day, today);
            final off = model.pairs(day) == 0;
            return Tap(
              label: '${dayShort[isoDay(day)]}, ${day.day}',
              onTap: () => onSelect(day),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(dayShort[isoDay(day)], maxLines: 1, softWrap: false, style: T.dayName.copyWith(color: Color.lerp(isToday ? c.link : c.muted, c.dayOnText, glow))),
                    SizedBox(height: scaled(context, 26), child: Center(child: Text('${day.day}', maxLines: 1, softWrap: false, style: (sel ? T.dayNumSel : T.dayNum).copyWith(color: Color.lerp(isToday ? c.link : (off ? c.muted : c.text), c.dayOnText, glow))))),
                    DayDots(kinds: model.kinds(day), solid: sel && c.daySolid, size: 5),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class SizedOverflowRow extends StatelessWidget {
  const SizedOverflowRow({super.key, required this.width, required this.child});
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => OverflowBox(fit: OverflowBoxFit.deferToChild, minWidth: width, maxWidth: width, child: child);
}

class _DayList extends StatelessWidget {
  const _DayList({required this.model, required this.date, required this.group, required this.subgroup, required this.teacher});
  final ScheduleModel model;
  final DateTime date;
  final String group;
  final int subgroup;
  final bool teacher;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final seen = <String>{};
    final items = [for (final it in model.items(date)) if (seen.add('${it.num}|${it.lesson.subject}')) it];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Label('${dayNames[isoDay(date)]}, ${formatDayDate(date)}${items.isEmpty ? '' : ' · ${pluralLessons(pairsCount(items))}'}'),
        if (items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: surfaceDecoration(c, groupRadius),
            child: Text(dayOff(model.pkg, date) ?? 'Свободный день', style: T.body.copyWith(color: c.muted)),
          )
        else
          _Island(children: [for (final it in items) _NextRow(lesson: it, date: date, group: group, subgroup: subgroup, teacher: teacher)]),
      ],
    );
  }
}

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('${date.day}', style: T.numeral.copyWith(color: c.text)),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(monthsGenitive[date.month - 1].cased, style: T.heading.copyWith(fontWeight: FontWeight.w500, fontSize: 20, height: 24 / 20, color: c.text)),
                const SizedBox(height: 2),
                Text(dayNames[isoDay(date)], style: T.caption.copyWith(height: 16 / 13, color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    const room = EdgeInsets.only(top: 18, bottom: 8);
    return Row(
      children: [
        Expanded(child: Padding(padding: room, child: Text(TypeSettings.caps(text), style: T.sectionLabel.copyWith(color: c.muted)))),
        if (action != null && onAction != null)
          Tap(
            label: action!,
            onTap: onAction!,
            child: Padding(padding: room, child: Text(action!, style: T.captionSemi.copyWith(color: c.link))),
          ),
      ],
    );
  }
}

class _Island extends StatelessWidget {
  const _Island({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(Divider(height: 1, thickness: 1, color: c.hairline));
      rows.add(children[i]);
    }
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: surfaceDecoration(c, groupRadius),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class _NextRow extends StatelessWidget {
  const _NextRow({required this.lesson, required this.date, required this.group, required this.subgroup, required this.teacher});
  final DayLesson lesson;
  final DateTime date;
  final String group;
  final int subgroup;
  final bool teacher;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: '${shortTime(lesson.bell.start)}, ${lesson.lesson.subject}',
      onTap: () {
        final (g, s) = _lessonTarget(lesson, teacher, group, subgroup);
        openLesson(context, date: date, group: g, subgroup: s, key: lesson.key, slot: lesson.num);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: scaled(context, 48).clamp(48, 64), child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(shortTime(lesson.bell.start), maxLines: 1, softWrap: false, style: T.bodyLink.copyWith(height: 20 / 15, color: c.muted)))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(shownSubject(context.app.store.subjects.value, lesson.lesson.subject), maxLines: 3, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text)),
                  const SizedBox(height: 4),
                  Align(alignment: Alignment.centerLeft, child: KindChip(kind: lesson.lesson.kind, solid: true)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.item});
  final SessionItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final lesson = item.lesson.lesson;
    return Tap(
      label: '${lesson.subject}, ${sessionWhen(item)}',
      onTap: () => openPreparation(context, item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lesson.subject, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text)),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            KindChip(kind: lesson.kind, solid: true),
            Text(sessionWhen(item), style: T.caption.copyWith(color: c.muted)),
            if (roomsLabel(lesson) != noRoomLabel) Text('ауд. ${roomsLabel(lesson)}', style: T.caption.copyWith(color: c.muted)),
          ]),
        ]),
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({required this.change, required this.onTap});
  final LessonChange change;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final (verb, tail) = changeVerb(change);
    final base = T.bodyLink.copyWith(fontWeight: FontWeight.w400, height: 20 / 15, color: c.text);
    return Tap(
      onTap: onTap,
      label: '${change.subject}, $verb$tail',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(style: base, children: [
                TextSpan(text: '${change.subject} в ${dayShort[change.day].toLowerCase()} '),
                TextSpan(text: verb, style: base.copyWith(fontWeight: FontWeight.w500, color: c.link)),
                TextSpan(text: tail),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.icon, required this.title, this.detail, this.count = 0, this.counted, required this.onTap});
  final String icon;
  final String title;
  final String? detail;
  final int count;
  final String Function(int count)? counted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              IconPad(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(fontSize: 16, height: 20 / 16, color: c.text)),
                    if (counted != null) LiveNumber(value: count, format: (v) => counted!(v.round()), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(height: 16 / 13, color: c.muted)),
                    if (detail != null) Text(detail!, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.caption.copyWith(height: 16 / 13, color: c.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AppIcon('chevron', size: 16, color: c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class NowCard extends StatelessWidget {
  const NowCard({super.key, required this.model, required this.date, required this.group, required this.subgroup, required this.names, this.teacher = false});
  final NowCardModel model;
  final DateTime date;
  final String group;
  final int subgroup;
  final Map<String, String> names;
  final bool teacher;

  String? get _countdown {
    final minutes = model.countdown;
    if (minutes == null) return null;
    final span = countdownParts(minutes).map((p) => '${p.value} ${p.unit}').join(' ');
    return switch (model.kind) {
      NowCardKind.live => 'Осталось $span',
      NowCardKind.before => 'Через $span',
      NowCardKind.pause => 'Звонок через $span',
      NowCardKind.window => 'Следующая через $span',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final lesson = model.lesson;
    final rooms = lesson == null ? '' : roomsLabel(lesson.lesson);
    final base = T.sentence.copyWith(color: c.text);
    final countdown = _countdown;
    final body = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: surfaceDecoration(c, groupRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lesson != null) ...[
            Text(shownSubject(context.app.store.subjects.value, lesson.lesson.subject), maxLines: 3, overflow: TextOverflow.ellipsis, style: base),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              KindChip(kind: lesson.lesson.kind, solid: true),
              if (rooms != noRoomLabel) Text('ауд. $rooms', style: T.caption.copyWith(color: c.muted)),
            ]),
            if (model.progress case final done?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: LiveBar(value: done, color: c.kindTone(lesson.lesson.kind)?.$1 ?? c.link, track: c.track),
              ),
            if (countdown != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(countdown, style: T.captionSemi.copyWith(color: c.link))),
            if (!teacher && context.app.store.prefs.value.markButtons) MarkRow(app: context.app, date: date, lesson: lesson, padding: const EdgeInsets.only(top: 4)),
          ] else
            Row(children: [
              Expanded(child: Text(model.title.cased, style: base)),
              const SizedBox(width: 12),
              if (c.pet) const CustomPaint(size: Size(84, 64), painter: FoxPainter(FoxLook(mode: FoxMode.sleep))) else Art(model.kind == NowCardKind.done ? 'flag' : 'sun', size: 52),
            ]),
        ],
      ),
    );
    if (lesson == null) return body;
    return Tap(
      label: '${model.title}: ${lesson.lesson.subject}',
      onTap: () {
        final (g, s) = _lessonTarget(lesson, teacher, group, subgroup);
        openLesson(context, date: date, group: g, subgroup: s, key: lesson.key, slot: lesson.num);
      },
      child: body,
    );
  }
}

(String, int) _lessonTarget(DayLesson item, bool teacher, String group, int subgroup) =>
    teacher ? (item.lesson.stream.firstOrNull?.code ?? group, item.lesson.subgroup) : (group, subgroup);
