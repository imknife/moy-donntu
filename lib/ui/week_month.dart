import 'package:flutter/material.dart';

import '../data/schedule_model.dart';
import '../domain/models.dart';
import '../domain/planned.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'day_chips.dart' show DayDots;
import 'day_pager.dart' show EmptyDay;
import 'derived.dart';
import 'motion.dart';
import 'schedule_env.dart';
import 'week_slide.dart' show weekAnchor;
import 'widgets.dart';
import 'theme.dart';
import 'type_settings.dart';

const _kindShort = {'lecture': 'ЛЕК', 'practice': 'ПРАК', 'lab': 'ЛАБ', 'exam': 'ЭКЗ', 'credit': 'ЗАЧ', 'consultation': 'КОНС', 'coursework': 'КП', 'other': 'ЗАН'};

const _dayColumn = 44.0;

const int _weekCount = 52 * 16;
const int _monthCount = 12 * 16;

class PeriodPager extends StatefulWidget {
  const PeriodPager({super.key, required this.env, required this.month});
  final ScheduleEnv env;
  final bool month;

  @override
  State<PeriodPager> createState() => _PeriodPagerState();
}

class _PeriodPagerState extends State<PeriodPager> {
  late final PageController _controller = PageController(initialPage: _pageOf(widget.env.selected.value));
  int _token = 0;
  bool _busy = false;

  int _pageOf(DateTime day) => widget.month ? (day.year - 2020) * 12 + day.month - 1 : daysBetween(weekAnchor, startOfIsoWeek(day)) ~/ 7;

  @override
  void initState() {
    super.initState();
    widget.env.selected.addListener(_onSelected);
  }

  @override
  void dispose() {
    widget.env.selected.removeListener(_onSelected);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onSelected() async {
    if (!_controller.hasClients) return;
    final target = _pageOf(widget.env.selected.value);
    final current = _controller.page!.round();
    if (target == current) return;
    if (!widget.env.motion) {
      _controller.jumpToPage(target);
      return;
    }
    final token = ++_token;
    _busy = true;
    final gap = target - current;
    if (gap.abs() > 1) _controller.jumpToPage(target - gap.sign);
    await _controller.animateToPage(target, duration: Motion.page, curve: Motion.enter);
    if (token == _token) _busy = false;
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n is ScrollStartNotification && n.dragDetails != null) {
      _busy = false;
      _token++;
    }
    return false;
  }

  void _onPage(int page) {
    final day = widget.env.selected.value;
    final step = page - _pageOf(day);
    if (_busy || step == 0) return;
    if (!widget.month) {
      widget.env.selected.value = addDays(day, 7 * step);
      return;
    }
    final last = DateTime.utc(day.year, day.month + step + 1, 0).day;
    widget.env.selected.value = DateTime.utc(day.year, day.month + step, day.day < last ? day.day : last);
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: PageView.builder(
          controller: _controller,
          itemCount: widget.month ? _monthCount : _weekCount,
          onPageChanged: _onPage,
          itemBuilder: (context, i) => widget.month ? MonthView(env: widget.env, first: DateTime.utc(2020, i + 1, 1)) : WeekView(env: widget.env, monday: addDays(weekAnchor, 7 * i)),
        ),
      );
}

String? _weekOff(GroupPackage pkg, List<DateTime> days) {
  final counts = <String, int>{};
  for (final d in days) {
    final reason = dayOff(pkg, d);
    if (reason == null) return null;
    counts[reason] = (counts[reason] ?? 0) + 1;
  }
  return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
}

class WeekView extends StatelessWidget {
  const WeekView({super.key, required this.env, required this.monday});
  final ScheduleEnv env;
  final DateTime monday;
  ScheduleModel get model => env.model;
  ValueNotifier<DateTime> get selected => env.selected;
  MskClock get clock => env.clock;
  void Function(DateTime day) get onDay => env.openDay;

  @override
  Widget build(BuildContext context) {
    return Derived<DateTime?>(
      listenable: selected,
      read: () => sameDay(startOfIsoWeek(selected.value), monday) ? selected.value : null,
      builder: (context, _) {
        final c = context.pal;
        final days = [for (var i = 0; i < 7; i++) addDays(monday, i)];
        final perDay = [for (final d in days) env.shown(d)];
        final starts = <int, Bell>{};
        for (final x in perDay.expand((l) => l)) {
          starts.putIfAbsent(x.num, () => x.bell);
        }
        final nums = starts.keys.toList()..sort((a, b) => starts[a]!.startMinutes - starts[b]!.startMinutes);
        if (nums.isEmpty) {
          return _Scroll(env: env, bare: true, children: [EmptyDay(title: _weekOff(model.pkg, days) ?? 'На этой неделе пар нет')]);
        }
        return _Scroll(env: env, children: [
            Row(
              children: [
                const SizedBox(width: _dayColumn),
                for (final num in nums)
                  Expanded(
                    child: Container(
                      height: scaled(context, 44),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(fit: BoxFit.scaleDown, child: Text(shortTime(starts[num]!.start), maxLines: 1, softWrap: false, style: T.microSemi.copyWith(color: c.text, fontSize: 11))),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(num >= plannedNumBase ? shortTime(starts[num]!.end) : '$num пара'.cased, maxLines: 1, softWrap: false, style: T.micro.copyWith(color: c.muted, fontSize: 10))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < 7; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: _dayColumn,
                      child: Tap(
                        label: '${dayShort[isoDay(days[i])]}, ${days[i].day}, открыть день',
                        onTap: () => onDay(days[i]),
                        child: Container(
                          height: scaled(context, 56),
                          margin: const EdgeInsets.only(right: 2),
                          decoration: BoxDecoration(
                            color: sameDay(days[i], selected.value) ? c.dayOn : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: sameDay(days[i], clock.value.today) && !sameDay(days[i], selected.value) ? c.link : Colors.transparent),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FittedBox(fit: BoxFit.scaleDown, child: Text(dayShort[isoDay(days[i])], maxLines: 1, softWrap: false, style: T.dayName.copyWith(color: sameDay(days[i], selected.value) ? c.dayOnText : c.muted))),
                              FittedBox(fit: BoxFit.scaleDown, child: Text('${days[i].day}', maxLines: 1, softWrap: false, style: T.dayNum.copyWith(color: sameDay(days[i], selected.value) ? c.dayOnText : c.text))),
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (final num in nums)
                      Expanded(
                        child: _Cell(
                          items: perDay[i].where((x) => x.num == num).toList(),
                          onOpen: (items) => items.length == 1 ? env.openLesson(CardRow(items.first, days[i])) : onDay(days[i]),
                        ),
                      ),
                  ],
                ),
              ),
        ]);
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.items, required this.onOpen});
  final List<DayLesson> items;
  final void Function(List<DayLesson> items) onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    if (items.isEmpty) {
      return Container(height: scaled(context, 56), margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: c.soft.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(8)));
    }
    final it = items.first;
    final tone = c.kindTone(it.lesson.kind);
    final room = roomsLabel(it.lesson);
    final roomShort = room.startsWith('аудитория') ? '—' : room.split(',').first;
    final fg = tone?.$1 ?? c.text;
    return Tap(
      label: '${kindLabel[it.lesson.kind] ?? 'Занятие'}, ${it.num >= plannedNumBase ? shortTime(it.bell.start) : '${it.num} пара'}, ${items.length > 1 ? 'открыть день' : 'открыть занятие'}',
      onTap: () => onOpen(items),
      child: Container(
        height: scaled(context, 56),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(color: tone?.$2 ?? c.soft, borderRadius: BorderRadius.circular(8)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(_kindShort[it.lesson.kind] ?? (kindLabel[it.lesson.kind] ?? ''), maxLines: 1, softWrap: false, style: T.microSemi.copyWith(fontSize: 10, color: fg, letterSpacing: 0.3, fontWeight: FontWeight.w700))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(roomShort, maxLines: 1, softWrap: false, style: T.microSemi.copyWith(color: fg))),
            if (items.length > 1) Text('+${items.length - 1}', style: T.micro.copyWith(fontSize: 9, color: fg)),
          ],
        ),
      ),
    );
  }
}

class MonthView extends StatelessWidget {
  const MonthView({super.key, required this.env, required this.first});
  final ScheduleEnv env;
  final DateTime first;
  ScheduleModel get model => env.model;
  ValueNotifier<DateTime> get selected => env.selected;
  MskClock get clock => env.clock;
  void Function(DateTime day) get onDay => env.openDay;

  @override
  Widget build(BuildContext context) {
    return Derived<int?>(
      listenable: selected,
      read: () => selected.value.year == first.year && selected.value.month == first.month ? selected.value.day : null,
      builder: (context, _) {
        final c = context.pal;
        final offset = isoDay(first) - 1;
        final count = DateTime.utc(first.year, first.month + 1, 0).day;
        final cells = offset + count;
        final rows = (cells / 7).ceil();
        return _Scroll(env: env, children: [
            Row(
              children: [
                for (var i = 1; i <= 7; i++) Expanded(child: Center(child: Text(dayShort[i], style: T.dayName.copyWith(color: c.muted)))),
              ],
            ),
            const SizedBox(height: 6),
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: () {
                        final n = r * 7 + col - offset + 1;
                        if (n < 1 || n > count) return SizedBox(height: scaled(context, 52));
                        final d = DateTime.utc(first.year, first.month, n);
                        return _MonthCell(day: d, kinds: env.kinds(d), selected: selected, clock: clock, onDay: onDay);
                      }(),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({required this.day, required this.kinds, required this.selected, required this.clock, required this.onDay});
  final DateTime day;
  final List<String> kinds;
  final ValueNotifier<DateTime> selected;
  final MskClock clock;
  final void Function(DateTime day) onDay;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final sel = sameDay(day, selected.value);
    final isToday = sameDay(day, clock.value.today);
    final accent = sel || isToday;
    return Tap(
      label: '${day.day}',
      onTap: () => onDay(day),
      child: Container(
        height: scaled(context, 52),
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: sel ? c.dayOn : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isToday && !sel ? c.link : Colors.transparent),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('${day.day}', style: (sel ? T.dayNumSel : T.dayNum).copyWith(color: sel ? c.dayOnText : (accent ? c.link : c.text))),
            const SizedBox(height: 3),
            DayDots(kinds: kinds, solid: sel && c.daySolid),
          ],
        ),
      ),
    );
  }
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.env, required this.children, this.bare = false});
  final bool bare;
  final ScheduleEnv env;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ScrollReporter(
      env: env,
      child: ValueListenableBuilder<double>(
        valueListenable: env.headerHeight,
        builder: (context, h, _) => ListView(
          padding: EdgeInsets.fromLTRB(bare ? 8 : 16, h, bare ? 8 : 16, 16 + MediaQuery.paddingOf(context).bottom),
          children: [
            if (bare) ...children else Container(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
              decoration: surfaceDecoration(context.pal, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ],
        ),
      ),
    );
  }
}
