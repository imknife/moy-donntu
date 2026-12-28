import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../domain/time_utils.dart';
import 'motion.dart';

final DateTime weekAnchor = DateTime.utc(2019, 12, 30);

typedef DayCell = Widget Function(BuildContext context, DateTime day, double glow);

class WeekSlide extends StatefulWidget {
  const WeekSlide({super.key, required this.selected, required this.cell, required this.plate, this.under, this.track, this.onWeek});
  final DateTime selected;
  final DayCell cell;
  final Widget plate;
  final Widget Function(BuildContext context, DateTime day)? under;
  final ValueListenable<double?>? track;
  final ValueChanged<int>? onWeek;

  @override
  State<WeekSlide> createState() => _WeekSlideState();
}

class _WeekSlideState extends State<WeekSlide> with TickerProviderStateMixin {
  late final AnimationController _week = AnimationController.unbounded(vsync: this, value: _weekOf(widget.selected).toDouble());
  late final AnimationController _column = AnimationController.unbounded(vsync: this, value: _columnOf(widget.selected).toDouble());
  double _speed = 0;

  static int _index(DateTime day) => daysBetween(weekAnchor, day);
  static int _weekOf(DateTime day) => (_index(day) / 7).floor();
  static int _columnOf(DateTime day) => _index(day) % 7;

  @override
  void initState() {
    super.initState();
    widget.track?.addListener(_follow);
  }

  @override
  void didUpdateWidget(WeekSlide old) {
    super.didUpdateWidget(old);
    if (old.track != widget.track) {
      old.track?.removeListener(_follow);
      widget.track?.addListener(_follow);
    }
    if (!sameDay(old.selected, widget.selected) && widget.track?.value == null) _settle();
  }

  @override
  void dispose() {
    widget.track?.removeListener(_follow);
    _week.dispose();
    _column.dispose();
    super.dispose();
  }

  void _follow() {
    final day = widget.track?.value;
    if (day == null) {
      _settle();
      return;
    }
    final week = (day / 7).floor();
    final column = day - week * 7;
    final turn = (column - 6).clamp(0.0, 1.0);
    _week.value = week + turn;
    _column.value = turn > 0 ? 6 * (1 - turn) : column;
  }

  void _settle() {
    final week = _weekOf(widget.selected).toDouble();
    final gap = week - _week.value;
    if (gap.abs() > 1) _week.value = week - gap.sign;
    final speed = _speed;
    _speed = 0;
    if (_week.value != week) springTo(_week, week, velocity: speed == 0 ? null : speed);
    final column = _columnOf(widget.selected).toDouble();
    if (_column.value != column) springTo(_column, column);
  }

  double get _width => context.size?.width ?? 360;

  void _drag(DragUpdateDetails details) {
    final home = _weekOf(widget.selected).toDouble();
    _week.value = (_week.value - details.primaryDelta! / _width).clamp(home - 1, home + 1);
  }

  void _drop(DragEndDetails details) {
    final speed = -(details.primaryVelocity ?? 0) / _width;
    final shift = _week.value - _weekOf(widget.selected);
    _speed = speed;
    if (speed.abs() > 1 ? speed * shift > 0 : shift.abs() > 0.3) {
      widget.onWeek!(shift > 0 ? 1 : -1);
    } else {
      _settle();
    }
  }

  Widget _row(BuildContext context, int week, double shift, {bool under = false}) => Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: under
                  ? widget.under!(context, addDays(weekAnchor, week * 7 + i))
                  : KeyedSubtree(
                      key: ValueKey(i),
                      child: widget.cell(context, addDays(weekAnchor, week * 7 + i), (1 - (_column.value - i - 7 * shift).abs()).clamp(0.0, 1.0)),
                    ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final strip = AnimatedBuilder(
      animation: Listenable.merge([_week, _column]),
      builder: (context, _) {
        final near = _week.value.round();
        final exact = (_week.value - near).abs() < 0.001;
        final base = exact ? near : _week.value.floor();
        final part = exact ? 0.0 : _week.value - base;
        Widget slide(double shift, Widget row) => FractionalTranslation(translation: Offset(shift, 0), child: row);
        return ClipRect(
          clipBehavior: exact ? Clip.none : Clip.hardEdge,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (widget.under != null) Positioned.fill(child: slide(-part, _row(context, base, 0, under: true))),
              if (widget.under != null && !exact) Positioned.fill(child: slide(1 - part, _row(context, base + 1, 0, under: true))),
              Positioned.fill(
                child: Align(
                  alignment: Alignment(-1 + _column.value / 3, 0),
                  child: FractionallySizedBox(widthFactor: 1 / 7, heightFactor: 1, child: widget.plate),
                ),
              ),
              slide(-part, _row(context, base, -part)),
              if (!exact) Positioned.fill(child: slide(1 - part, _row(context, base + 1, 1 - part))),
            ],
          ),
        );
      },
    );
    if (widget.onWeek == null) return RepaintBoundary(child: strip);
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: _drop,
      child: RepaintBoundary(child: strip),
    );
  }
}
