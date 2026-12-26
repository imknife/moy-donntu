import 'package:flutter/material.dart';

import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'day_pager.dart';
import 'schedule_env.dart';
import 'theme.dart';

class DayFeed extends StatefulWidget {
  const DayFeed({super.key, required this.env, required this.showCancelled, required this.hiddenKinds, required this.showGaps});
  final ScheduleEnv env;
  final bool showCancelled;
  final Set<String> hiddenKinds;
  final bool showGaps;

  @override
  State<DayFeed> createState() => _DayFeedState();
}

class _DayFeedState extends State<DayFeed> {
  late DateTime _anchor = widget.env.selected.value;
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  bool _internal = false;

  @override
  void initState() {
    super.initState();
    widget.env.selected.addListener(_onSelected);
  }

  @override
  void dispose() {
    widget.env.selected.removeListener(_onSelected);
    _scroll.dispose();
    super.dispose();
  }

  void _onSelected() {
    if (_internal) return;
    setState(() {
      _anchor = widget.env.selected.value;
      _keys.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _track() {
    final own = context.findRenderObject();
    if (own is! RenderBox || !own.hasSize) return;
    int? current;
    for (final e in _keys.entries) {
      final box = e.value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: own).dy;
      if (top <= widget.env.headerHeight.value + 12 && (current == null || e.key > current)) current = e.key;
    }
    if (current == null) return;
    final day = addDays(_anchor, current);
    if (sameDay(day, widget.env.selected.value)) return;
    _internal = true;
    widget.env.selected.value = day;
    _internal = false;
  }

  Widget _day(int offset) {
    final date = addDays(_anchor, offset);
    return KeyedSubtree(
      key: _keys.putIfAbsent(offset, GlobalKey.new),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _DayTitle(date: date, today: sameDay(date, widget.env.clock.value.today), empty: widget.env.shown(date).isEmpty, off: dayOff(widget.env.model.pkg, date)),
        if (widget.env.shown(date).isNotEmpty)
          ...DayBlocks(env: widget.env, date: date, showCancelled: widget.showCancelled, hiddenKinds: widget.hiddenKinds, showGaps: widget.showGaps).build(context),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    const center = ValueKey('feed');
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (_) {
        _track();
        return false;
      },
      child: ValueListenableBuilder<double>(
        valueListenable: widget.env.headerHeight,
        builder: (context, h, child) => Padding(padding: EdgeInsets.only(top: h), child: child),
        child: CustomScrollView(
          key: ValueKey(_anchor),
          controller: _scroll,
          center: center,
          slivers: [
            SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 8), sliver: SliverList.builder(itemBuilder: (context, i) => _day(-i - 1))),
            SliverPadding(
              key: center,
              padding: EdgeInsets.fromLTRB(8, 0, 8, 76 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverList.builder(itemBuilder: (context, i) => _day(i)),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayTitle extends StatelessWidget {
  const _DayTitle({required this.date, required this.today, required this.empty, required this.off});
  final DateTime date;
  final bool today;
  final bool empty;
  final String? off;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: today ? 'Сегодня, ${formatDayDate(date)}' : '${dayNames[isoDay(date)]}, ${formatDayDate(date)}', style: T.captionSemi.copyWith(color: today ? c.link : (empty ? c.muted : c.text))),
        if (empty) TextSpan(text: ' · ${(off ?? 'Свободный день').toLowerCase()}', style: T.caption.copyWith(color: c.muted)),
      ])),
    );
  }
}
