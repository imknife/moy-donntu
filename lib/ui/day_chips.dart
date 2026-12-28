import 'package:flutter/material.dart';

import '../domain/time_utils.dart';
import 'derived.dart';
import 'schedule_env.dart';
import 'theme.dart';
import 'week_slide.dart';
import 'widgets.dart' show scaled;

class DayChips extends StatelessWidget {
  const DayChips({super.key, required this.env});
  final ScheduleEnv env;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final side = MediaQuery.sizeOf(context).width < 336 ? 6.0 : 12.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Derived<DateTime>(
        listenable: env.selected,
        read: () => env.selected.value,
        builder: (context, selected) => WeekSlide(
          selected: selected,
          track: env.dayTrack,
          onWeek: (step) => env.selected.value = addDays(env.selected.value, 7 * step),
          plate: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: DecoratedBox(decoration: BoxDecoration(color: c.dayOn, borderRadius: rounded(10)))),
          cell: (context, day, glow) => _Chip(
            day: day,
            glow: glow,
            kinds: env.model.kinds(day),
            today: sameDay(day, env.clock.value.today),
            onTap: () => env.selected.value = day,
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.day, required this.glow, required this.kinds, required this.today, required this.onTap});
  final DateTime day;
  final double glow;
  final List<String> kinds;
  final bool today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final sel = glow > 0.5;
    return Tap(
      label: '${dayShort[isoDay(day)]}, ${day.day}',
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Container(
            padding: const EdgeInsets.only(top: 2, bottom: 3),
            decoration: BoxDecoration(borderRadius: rounded(10), border: Border.all(color: today ? c.link.withValues(alpha: 1 - glow) : Colors.transparent)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(dayShort[isoDay(day)], maxLines: 1, softWrap: false, style: T.dayName.copyWith(color: Color.lerp(today ? c.link : c.muted, c.dayOnText, glow))),
                SizedBox(height: scaled(context, 24), child: Center(child: Text('${day.day}', maxLines: 1, softWrap: false, style: (sel ? T.dayNumSel : T.dayNum).copyWith(color: Color.lerp(today ? c.link : c.text, c.dayOnText, glow))))),
                const SizedBox(height: 1),
                DayDots(kinds: kinds, solid: sel && c.daySolid),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DayDots extends StatelessWidget {
  const DayDots({super.key, required this.kinds, required this.solid, this.size = 4});
  final List<String> kinds;
  final bool solid;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SizedBox(
      height: size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var n = 0; n < kinds.length; n++)
            Padding(
              padding: EdgeInsets.only(left: n == 0 ? 0 : 3),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(shape: BoxShape.circle, color: solid ? null : (c.kindTone(kinds[n])?.$1 ?? c.axis), border: solid ? Border.all(color: c.dayOnText, width: 1) : null),
              ),
            ),
        ],
      ),
    );
  }
}
