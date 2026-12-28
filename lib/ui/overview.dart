import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../data/session_items.dart';
import '../domain/attendance.dart';
import '../domain/deadline.dart';
import '../domain/models.dart';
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
import 'icons.dart';
import 'lesson_card.dart';
import 'lesson_route.dart';
import 'notices_page.dart';
import 'results_page.dart';
import 'scope.dart';
import 'season_sky.dart';
import 'session_page.dart';
import 'theme.dart';
import 'widgets.dart' show scaled;
import 'type_settings.dart';
import 'year_entry.dart';

const double _dateHeight = 72;
const double _headerGap = 14;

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
      if (context.pal.season != Season.none) Positioned.fill(child: SeasonSky(shift: _scrolled, shown: _front, ground: _headerHeight(context))),
      Positioned.fill(key: const ValueKey('overview'), child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: body)),
      Positioned(top: 0, left: 0, right: 0, height: MediaQuery.paddingOf(context).top, child: _TopVeil(scrolled: _scrolled, from: _headerHeight(context))),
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
    final changes = model == null || teacher ? const <LessonChange>[] : visibleChanges(model.pkg, app.clock.now(), model.subgroup);
    final deadlines = app.store.deadlines.value;
    final openList = [for (final d in deadlines) if (d.done == settlingDeadlines.contains(d.id)) d.copyWith(done: false)]..sort(deadlineOrder);
    final actual = {for (final d in deadlines) d.id: d};
    final active = deadlines.where((d) => !d.done).length;
    final overdue = overdueDeadlines(deadlines, today, minute);
    final pending = card == null || !onToday ? const <DayLesson>[] : _lessonsAfter(card, items);
    final ahead = onToday ? _agenda(context, waiting: waiting.take(3).toList(), session: [for (final x in rest) if (!sameDay(x.date, today) || !pending.any((p) => p.key == x.lesson.key)) x], deadlines: openList, actual: actual, today: today, minute: minute) : const <Widget>[];
    final misses = model == null || teacher ? null : missesOf(app).total;
    Widget action(String label, String icon, String route) => Tap(
          label: label,
          onTap: () => context.open(route),
          child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(icon, size: 22, color: pal.text))),
        );
    return LayoutBuilder(
      builder: (context, box) => RefreshIndicator(
        onRefresh: app.refreshAll,
        color: pal.link,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: _headerHeight(context),
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, pal.season == Season.newYear ? garlandRoom : 0, 16, _headerGap),
                child: Row(children: [
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _DateBlock(date: today))),
                  Transform.translate(offset: const Offset(11, 0), child: Row(children: [const GiftButton(), action('Поиск', 'search', 'search'), const NoticeBell()])),
                ]),
              ),
            ),
            PhysicalModel(
              color: pal.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: Container(
              constraints: BoxConstraints(minHeight: max(0, box.maxHeight - _headerHeight(context))),
              padding: EdgeInsets.only(top: 12, bottom: 16 + MediaQuery.paddingOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (sel.group.isEmpty && !teacher) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: PrimaryButton(label: 'Выбрать группу', onTap: () => context.open('groups'))),
                if (model != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: _DayStrip(model: model, today: today, selected: shown, onSelect: (d) => _day.value = sameDay(d, today) ? null : d)),
                if (hero) near && !teacher ? ExamDayCard(item: exam, today: today, minute: minute) : SessionHero(item: exam, today: today, study: true),
                if (model != null && card != null && onToday && (exam == null || routine)) NowCard(model: card, date: today, group: sel.group, subgroup: sel.subgroup, names: app.names, teacher: teacher),
                if (pending.isNotEmpty) ...[
                  const _Head('Дальше'),
                  for (final x in pending) _LessonLine(lesson: x, date: today, group: sel.group, subgroup: sel.subgroup, teacher: teacher),
                ],
                if (model != null && !onToday) Arrive(key: ValueKey(shown), child: _DayList(model: model, date: shown, group: sel.group, subgroup: sel.subgroup, teacher: teacher)),
                if (ahead.isNotEmpty) ...[
                  _Head('Ближайшее', action: rest.isEmpty ? null : 'Вся сессия', onAction: () => context.open('session')),
                  ...ahead,
                ],
                const _Rule(),
                _FactLine(
                  title: 'Дедлайны',
                  value: active == 0 ? 'Добавить' : '$active ${plural(active, 'активный', 'активных', 'активных')}${overdue > 0 ? ', просрочено $overdue' : ''}',
                  onTap: () => active == 0 && deadlines.isEmpty ? showDeadlineSheet(context) : context.open('deadlines'),
                ),
                if (teacher) _FactLine(title: 'Журнал', value: 'Группы', onTap: () => context.open('journal')),
                if (misses != null) _FactLine(title: 'Мои пропуски', count: misses, onTap: () => context.open('attendance')),
                if (changes.isNotEmpty) _FactLine(title: 'Изменения в расписании', count: changes.length, onTap: () => context.open('changes')),
                if (!teacher) const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: YearCard()),
                const _Rule(),
                const QuickActions(),
              ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _headerHeight(BuildContext context) => (context.pal.season == Season.newYear ? garlandRoom : 0) + _dateHeight * min(1.5, scaled(context, 1)) + _headerGap;

  List<Widget> _agenda(BuildContext context, {required List<SessionItem> waiting, required List<SessionItem> session, required List<Deadline> deadlines, required Map<String, Deadline> actual, required DateTime today, required int minute}) {
    final entries = <({DateTime date, int minute, Widget Function(Widget lead) row})>[
      for (final x in waiting) (date: x.date, minute: x.lesson.bell.startMinutes, row: (lead) => _WaitingLine(lead: lead, item: x)),
      for (final x in session) (date: x.date, minute: x.lesson.bell.startMinutes, row: (lead) => _SessionLine(lead: lead, item: x)),
      for (final d in deadlines) (date: d.dueDate ?? today, minute: d.dueMinute, row: (lead) => DeadlineRow(key: ValueKey(d.id), item: actual[d.id]!, today: today, minute: minute, lead: lead)),
    ]..sort((a, b) => a.date != b.date ? a.date.compareTo(b.date) : a.minute.compareTo(b.minute));
    DateTime? last;
    return [
      for (final e in entries.take(waiting.length + 5))
        e.row(_DateLead(date: last == e.date ? null : last = e.date, today: today)),
    ];
  }

  List<SessionItem> _waiting(AppController app, ScheduleModel model, DateTime today, int minute) {
    final known = {for (final r in app.store.results.value) r.id: r};
    return [
      for (final x in sessionItems(model))
        if (x.lesson.lesson.kind != 'consultation' && recentlyPassed(x.date, today) && lessonOver(x.date, x.lesson, today, minute) && !(known['${x.lesson.lesson.kind}|${x.lesson.lesson.subject}']?.covers(ymd(x.date)) ?? false)) x,
    ];
  }

  List<DayLesson> _lessonsAfter(NowCardModel card, List<DayLesson> items) {
    final lesson = card.lesson;
    if (lesson == null) return const [];
    final seen = {lesson.num};
    return [for (final x in items) if (x.bell.startMinutes > lesson.bell.startMinutes && seen.add(x.num)) x];
  }
}

class _TopVeil extends StatelessWidget {
  const _TopVeil({required this.scrolled, required this.from});
  final ValueNotifier<double> scrolled;
  final double from;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: scrolled,
          builder: (context, _) => ColoredBox(color: context.pal.surface.withValues(alpha: ((scrolled.value - from + 28) / 28).clamp(0.0, 1.0)), child: const SizedBox.expand()),
        ),
      );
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
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: shape, border: Border.all(color: edge)), child: const SizedBox.expand()),
        );
    return LayoutBuilder(
      builder: (context, box) => SizedOverflowRow(
        width: box.maxWidth,
        child: WeekSlide(
          selected: selected,
          under: (context, day) => card(Colors.transparent, edge: sameDay(day, today) && !sameDay(day, selected) ? c.link : Colors.transparent),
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
        _Head('${dayNames[isoDay(date)]}, ${formatDayDate(date)}'),
        if (items.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 8), child: Text(dayOff(model.pkg, date) ?? 'Свободный день', style: T.body.copyWith(color: c.muted)))
        else
          for (final it in items) _LessonLine(lesson: it, date: date, group: group, subgroup: subgroup, teacher: teacher),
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
      padding: const EdgeInsets.only(top: 4),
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

class _Head extends StatelessWidget {
  const _Head(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(children: [
          Expanded(child: Text(text.cased, style: T.heading.copyWith(color: c.text))),
          if (action != null && onAction != null)
            Tap(
              label: action!,
              onTap: onAction!,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Text(action!.cased, style: T.captionSemi.copyWith(color: c.link))),
            ),
        ]),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 6), child: Container(height: 1, color: context.pal.hairline));
}

double _leadWidth(BuildContext context) => scaled(context, 54).clamp(54, 84);

class _DateLead extends StatelessWidget {
  const _DateLead({required this.date, required this.today});
  final DateTime? date;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final day = date;
    return SizedBox(
      width: _leadWidth(context),
      child: day == null
          ? null
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${day.day}', style: T.subject.copyWith(fontWeight: FontWeight.w600, color: sameDay(day, today) ? c.link : c.text)),
                  Text(monthsGenitive[day.month - 1].substring(0, 3), style: T.micro.copyWith(color: sameDay(day, today) ? c.link : c.muted)),
                ]),
              ),
            ),
    );
  }
}

class _AgendaLine extends StatelessWidget {
  const _AgendaLine({required this.lead, required this.title, required this.detail, required this.onTap});
  final Widget lead;
  final String title;
  final Widget detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: title,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          lead,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: c.text)),
              const SizedBox(height: 2),
              detail,
            ]),
          ),
        ]),
      ),
    );
  }
}

class _KindLine extends StatelessWidget {
  const _KindLine({required this.kind, required this.parts});
  final String kind;
  final List<String> parts;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final base = T.caption.copyWith(color: c.muted);
    return Text.rich(TextSpan(style: base, children: [
      TextSpan(text: kindLabel[kind] ?? '', style: base.copyWith(fontWeight: FontWeight.w600, color: c.kindTone(kind)?.$1 ?? c.text)),
      for (final p in parts) TextSpan(text: ', $p'),
    ]));
  }
}

class _LessonLine extends StatelessWidget {
  const _LessonLine({required this.lesson, required this.date, required this.group, required this.subgroup, required this.teacher});
  final DayLesson lesson;
  final DateTime date;
  final String group;
  final int subgroup;
  final bool teacher;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final rooms = roomsLabel(lesson.lesson);
    return _AgendaLine(
      lead: SizedBox(
        width: _leadWidth(context),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(right: 8), child: Text(shortTime(lesson.bell.start), maxLines: 1, softWrap: false, style: T.subject.copyWith(color: c.muted)))),
      ),
      title: shownSubject(context.app.store.subjects.value, lesson.lesson.subject),
      detail: _KindLine(kind: lesson.lesson.kind, parts: [if (rooms != noRoomLabel) 'ауд. $rooms']),
      onTap: () {
        final (g, s) = _lessonTarget(lesson, teacher, group, subgroup);
        openLesson(context, date: date, group: g, subgroup: s, key: lesson.key, slot: lesson.num);
      },
    );
  }
}

class _SessionLine extends StatelessWidget {
  const _SessionLine({required this.lead, required this.item});
  final Widget lead;
  final SessionItem item;

  @override
  Widget build(BuildContext context) {
    final lesson = item.lesson.lesson;
    final rooms = roomsLabel(lesson);
    return _AgendaLine(
      lead: lead,
      title: lesson.subject,
      detail: _KindLine(kind: lesson.kind, parts: ['${dayShort[isoDay(item.date)].toLowerCase()} в ${shortTime(item.lesson.bell.start)}', if (rooms != noRoomLabel) 'ауд. $rooms']),
      onTap: () => openPreparation(context, item),
    );
  }
}

class _WaitingLine extends StatelessWidget {
  const _WaitingLine({required this.lead, required this.item});
  final Widget lead;
  final SessionItem item;

  @override
  Widget build(BuildContext context) {
    final lesson = item.lesson.lesson;
    return _AgendaLine(
      lead: lead,
      title: lesson.subject,
      detail: Text('Записать ${lesson.kind == 'credit' ? 'зачёт' : 'оценку'}', style: T.captionSemi.copyWith(color: context.pal.link)),
      onTap: () => askResult(context, subject: lesson.subject, kind: lesson.kind),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({required this.title, required this.onTap, this.value = '', this.count});
  final String title;
  final String value;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final style = T.subject.copyWith(color: c.muted);
    return Tap(
      label: title,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
          child: Row(children: [
            Expanded(child: Text(title.cased, style: T.subject.copyWith(color: c.text))),
            const SizedBox(width: 12),
            if (count == null) ConstrainedBox(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.5), child: Text(value, textAlign: TextAlign.end, style: style)) else LiveNumber(value: count!, format: (v) => '${v.round()}', style: style),
            const SizedBox(width: 6),
            AppIcon('chevron', size: 16, color: c.muted),
          ]),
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
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (lesson != null) ...[
            if (countdown != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(countdown, style: T.display.copyWith(fontSize: 30, height: 36 / 30, color: c.text))),
            Text(shownSubject(context.app.store.subjects.value, lesson.lesson.subject), maxLines: 3, overflow: TextOverflow.ellipsis, style: T.heading.copyWith(color: c.text)),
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
