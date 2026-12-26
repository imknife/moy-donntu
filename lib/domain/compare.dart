import 'models.dart';
import 'schedule.dart';
import 'study_tools.dart';
import 'time_utils.dart';

class CompareDay {
  const CompareDay({required this.date, required this.left, required this.right, required this.free, required this.together});
  final DateTime date;
  final TimeSpan? left;
  final TimeSpan? right;
  final List<TimeSpan> free;
  final List<TimeSpan> together;
}

List<TimeSpan> busySpans(List<DayLesson> items) => [for (final it in items) TimeSpan(it.bell.startMinutes, it.bell.endMinutes)];

TimeSpan? dayBounds(List<DayLesson> items) {
  if (items.isEmpty) return null;
  final spans = busySpans(items);
  return TimeSpan(spans.map((s) => s.from).reduce((a, b) => a < b ? a : b), spans.map((s) => s.to).reduce((a, b) => a > b ? a : b));
}

List<TimeSpan> _overlaps(List<TimeSpan> a, List<TimeSpan> b) {
  final out = <TimeSpan>[];
  for (final x in a) {
    for (final y in b) {
      final from = x.from > y.from ? x.from : y.from, to = x.to < y.to ? x.to : y.to;
      if (to <= from) continue;
      if (!out.any((o) => o.from == from && o.to == to)) out.add(TimeSpan(from, to));
    }
  }
  return out..sort((p, q) => p.from - q.from);
}

CompareDay compareDay(DateTime date, List<DayLesson> left, List<DayLesson> right, List<Bell> bells) {
  final a = busySpans(left), b = busySpans(right);
  final from = dayBounds(left), to = dayBounds(right);
  return CompareDay(date: date, left: from, right: to, free: from == null && to == null ? const [] : commonWindows(bells, a, b), together: _overlaps(a, b));
}

String spanLabel(TimeSpan span) => '${minutesToTime(span.from)}–${minutesToTime(span.to)}';
