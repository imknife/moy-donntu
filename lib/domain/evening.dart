import 'schedule.dart';
import 'time_utils.dart';

const eveningMinute = 20 * 60;

const eveningDays = 14;

const eveningIdBase = 70000;

const examIdBase = 71000;

const markIdBase = 72000;

const examNotesLimit = 30;

typedef EveningNote = ({int id, int at, String title, String body});

List<EveningNote> eveningNotes({required List<DayLesson> Function(DateTime day) items, required DateTime today, required int nowMillis}) {
  final out = <EveningNote>[];
  for (var i = 0; i < eveningDays; i++) {
    final evening = addDays(today, i);
    final at = evening.add(const Duration(minutes: eveningMinute - mskOffsetMin)).millisecondsSinceEpoch;
    final lessons = items(addDays(evening, 1));
    if (at <= nowMillis || lessons.isEmpty) continue;
    final first = lessons.first;
    final rest = pairsCount(lessons) - 1;
    out.add((
      id: eveningIdBase + i,
      at: at,
      title: 'Завтра с ${shortTime(first.bell.start)}',
      body: [
        '${kindLabel[first.lesson.kind] ?? 'Занятие'}: ${first.lesson.subject}',
        if (roomsLabel(first.lesson) != noRoomLabel) 'ауд. ${roomsLabel(first.lesson)}',
        if (rest > 0) 'и ещё ${pluralLessons(rest)}',
      ].join(' · '),
    ));
  }
  return out;
}

int eveningBefore(DateTime day) => addDays(day, -1).add(const Duration(minutes: eveningMinute - mskOffsetMin)).millisecondsSinceEpoch;

List<EveningNote> examNotes({required List<({DateTime date, DayLesson lesson})> session, required int nowMillis}) {
  final days = <DateTime, List<DayLesson>>{};
  for (final x in session) {
    if (eveningBefore(x.date) > nowMillis) days.putIfAbsent(x.date, () => []).add(x.lesson);
  }
  String kind(DayLesson it) => kindLabel[it.lesson.kind] ?? 'Занятие';
  String place(DayLesson it) => [it.lesson.subject, if (roomsLabel(it.lesson) != noRoomLabel) 'ауд. ${roomsLabel(it.lesson)}'].join(' · ');
  return [
    for (final (i, e) in days.entries.take(examNotesLimit).indexed)
      (
        id: examIdBase + i,
        at: eveningBefore(e.key),
        title: 'Завтра ${kind(e.value.first).toLowerCase()} в ${shortTime(e.value.first.bell.start)}',
        body: [place(e.value.first), for (final it in e.value.skip(1)) '${kind(it)} в ${shortTime(it.bell.start)}: ${place(it)}'].join('\n'),
      ),
  ];
}

List<EveningNote> markNotes({required List<DayLesson> Function(DateTime day) lessons, required DateTime today, required int nowMillis}) {
  final out = <EveningNote>[];
  for (var i = 0; i < eveningDays; i++) {
    final day = addDays(today, i);
    final items = lessons(day);
    if (items.isEmpty) continue;
    final end = items.map((x) => x.bell.endMinutes).reduce((a, b) => a > b ? a : b);
    final at = day.add(Duration(minutes: end + 10 - mskOffsetMin)).millisecondsSinceEpoch;
    if (at > nowMillis) out.add((id: markIdBase + i, at: at, title: 'Отметьте пары', body: 'Сегодня было ${pluralLessons(pairsCount(items))}'));
  }
  return out;
}
