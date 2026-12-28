import 'exam_topics.dart';
import 'schedule.dart';
import 'study_log.dart';
import 'time_utils.dart';

const eveningMinute = 20 * 60;

const eveningDays = 14;

const eveningIdBase = 70000;

const examIdBase = 71000;

const markIdBase = 72000;

const examNotesLimit = 30;

const ticketIdBase = 73000;

const focusId = 74000;

const ticketMinute = 9 * 60;

typedef EveningNote = ({int id, int at, String title, String body, String page});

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
      page: '',
    ));
  }
  return out;
}

int eveningBefore(DateTime day) => addDays(day, -1).add(const Duration(minutes: eveningMinute - mskOffsetMin)).millisecondsSinceEpoch;

const examAhead = [7, 3];

List<EveningNote> examNotes({required List<({DateTime date, DayLesson lesson})> session, required int nowMillis, List<ExamTopic> topics = const []}) {
  final days = <DateTime, List<DayLesson>>{};
  for (final x in session) {
    if (eveningBefore(x.date) > nowMillis) days.putIfAbsent(x.date, () => []).add(x.lesson);
  }
  String kind(DayLesson it) => kindLabel[it.lesson.kind] ?? 'Занятие';
  String place(DayLesson it) => [it.lesson.subject, if (roomsLabel(it.lesson) != noRoomLabel) 'ауд. ${roomsLabel(it.lesson)}'].join(' · ');
  String? left(DayLesson it) {
    final open = topicsOf(topics, it.lesson.subject).where((t) => !t.done).length;
    return open == 0 || it.lesson.kind == 'consultation' ? null : 'Осталось $open ${plural(open, 'билет', 'билета', 'билетов')}';
  }

  String page(DayLesson it) => 'exam?subject=${Uri.encodeQueryComponent(it.lesson.subject)}';
  final byEvening = <int, ({String title, String body, String page})>{
    for (final e in days.entries)
      eveningBefore(e.key): (
        title: 'Завтра ${kind(e.value.first).toLowerCase()} в ${shortTime(e.value.first.bell.start)}',
        body: [place(e.value.first), for (final it in e.value.skip(1)) '${kind(it)} в ${shortTime(it.bell.start)}: ${place(it)}', ?left(e.value.first)].join('\n'),
        page: page(e.value.first),
      ),
  };
  for (final ahead in examAhead.reversed) {
    for (final e in days.entries) {
      final it = e.value.where((x) => x.lesson.kind != 'consultation').firstOrNull;
      final at = eveningBefore(addDays(e.key, 1 - ahead));
      if (it == null || at <= nowMillis || byEvening.containsKey(at)) continue;
      byEvening[at] = (title: '${kind(it)} через $ahead ${plural(ahead, 'день', 'дня', 'дней')}', body: [it.lesson.subject, ?left(it)].join('\n'), page: page(it));
    }
  }
  final evenings = byEvening.keys.toList()..sort();
  return [
    for (final (i, at) in evenings.take(examNotesLimit).indexed) (id: examIdBase + i, at: at, title: byEvening[at]!.title, body: byEvening[at]!.body, page: byEvening[at]!.page),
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
    if (at > nowMillis) out.add((id: markIdBase + i, at: at, title: 'Отметьте пары', body: 'Сегодня было ${pluralLessons(pairsCount(items))}', page: 'attendance'));
  }
  return out;
}

List<EveningNote> ticketNotes({required List<({DateTime date, DayLesson lesson})> session, required List<ExamTopic> topics, required DateTime today, required int nowMillis}) {
  final out = <EveningNote>[];
  for (var i = 0; i < eveningDays; i++) {
    final day = addDays(today, i);
    final at = day.add(const Duration(minutes: ticketMinute - mskOffsetMin)).millisecondsSinceEpoch;
    if (at <= nowMillis || session.any((x) => sameDay(x.date, day) && x.lesson.lesson.kind != 'consultation')) continue;
    for (final x in session) {
      if (!x.date.isAfter(day) || x.lesson.lesson.kind == 'consultation') continue;
      final ticket = ticketOfDay(topicsOf(topics, x.lesson.lesson.subject), day);
      if (ticket == null) continue;
      out.add((
        id: ticketIdBase + i,
        at: at,
        title: 'Билет дня · ${ticket.subject}',
        body: ticket.title,
        page: 'ticket?subject=${Uri.encodeQueryComponent(ticket.subject)}&id=${Uri.encodeQueryComponent(ticket.id)}',
      ));
      break;
    }
  }
  return out;
}
