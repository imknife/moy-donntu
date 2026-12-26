import 'schedule.dart';
import 'subject_card.dart';
import 'time_utils.dart';

enum Visit { present, absent, cancelled }

const visitLabel = {Visit.present: 'Был', Visit.absent: 'Не был', Visit.cancelled: 'Пары не было'};

enum AbsenceReason { noReason, sick, excused }

const absenceLabel = {AbsenceReason.noReason: 'Без причины', AbsenceReason.sick: 'По болезни', AbsenceReason.excused: 'Уважительная'};

const attendanceKinds = {'lecture', 'practice', 'lab'};

bool countsAttendance(DayLesson it) => attendanceKinds.contains(it.lesson.kind) && !it.key.startsWith('own-');

class LessonMark {
  const LessonMark({required this.date, required this.key, required this.subject, required this.kind, this.num = 0, this.visit = Visit.absent, this.reason = AbsenceReason.noReason});
  final String date;
  final String key;
  final String subject;
  final String kind;
  final int num;
  final Visit visit;
  final AbsenceReason reason;

  String get id => '$date|$key';

  LessonMark copyWith({Visit? visit, AbsenceReason? reason}) => LessonMark(date: date, key: key, subject: subject, kind: kind, num: num, visit: visit ?? this.visit, reason: reason ?? this.reason);

  factory LessonMark.of(DateTime date, DayLesson it, Visit visit) => LessonMark(date: ymd(date), key: it.key, subject: it.lesson.subject, kind: it.lesson.kind, num: it.num, visit: visit);

  factory LessonMark.fromJson(Map<String, dynamic> j) => LessonMark(
        date: j['date'] as String,
        key: j['key'] as String,
        subject: j['subject'] as String? ?? '',
        kind: j['kind'] as String? ?? '',
        num: j['num'] as int? ?? 0,
        visit: Visit.values.firstWhere((v) => v.name == j['visit'], orElse: () => Visit.absent),
        reason: AbsenceReason.values.firstWhere((r) => r.name == j['reason'], orElse: () => AbsenceReason.noReason),
      );

  Map<String, dynamic> toJson() => {'date': date, 'key': key, 'subject': subject, 'kind': kind, 'num': num, 'visit': visit.name, 'reason': reason.name};
}

typedef PastLesson = ({DateTime date, DayLesson lesson});

bool lessonStarted(DateTime day, DayLesson it, DateTime today, int minute) => day.isBefore(today) || (sameDay(day, today) && it.bell.startMinutes <= minute);

bool lessonOver(DateTime day, DayLesson it, DateTime today, int minute) => day.isBefore(today) || (sameDay(day, today) && it.bell.endMinutes <= minute);

Iterable<DayLesson> countedLessons(List<DayLesson> items) sync* {
  final seen = <String>{};
  for (final it in items) {
    if (countsAttendance(it) && seen.add('${it.num}|${it.lesson.subject}')) yield it;
  }
}

List<PastLesson> pastLessons({required List<DayLesson> Function(DateTime day) items, required String? semesterStart, required DateTime today, required int minute}) {
  final start = semesterStart == null ? null : parseYmd(semesterStart);
  if (start == null) return const [];
  return [
    for (var day = start; !day.isAfter(today); day = addDays(day, 1))
      for (final it in countedLessons(items(day)))
        if (lessonOver(day, it, today, minute)) (date: day, lesson: it),
  ];
}

class SubjectMisses {
  const SubjectMisses({required this.subject, this.present = 0, this.absent = 0, this.cancelled = 0, this.unmarked = 0, this.extra = 0, this.limit = 0});
  final String subject;
  final int present;
  final int absent;
  final int cancelled;
  final int unmarked;
  final int extra;
  final int limit;

  int get total => absent + extra;

  int? get left => limit == 0 ? null : limit - total;

  bool get overLimit => limit > 0 && total > limit;
}

class MissesSummary {
  const MissesSummary(this.subjects);
  final List<SubjectMisses> subjects;

  int _sum(int Function(SubjectMisses s) pick) => subjects.fold(0, (sum, s) => sum + pick(s));

  int get total => _sum((s) => s.total);

  int get unmarked => _sum((s) => s.unmarked);

  int get present => _sum((s) => s.present);

  int get marked => _sum((s) => s.present + s.absent);
}

MissesSummary missesSummary({required List<PastLesson> past, required String? semesterStart, required List<LessonMark> marks, required SubjectCards cards}) {
  final from = semesterStart ?? '';
  final current = [for (final m in marks) if (m.date.compareTo(from) >= 0) m];
  final known = {for (final m in current) m.id};
  final counts = <String, Map<Visit, int>>{};
  for (final m in current) {
    final bySubject = counts.putIfAbsent(m.subject, () => {});
    bySubject[m.visit] = (bySubject[m.visit] ?? 0) + 1;
  }
  final unmarked = <String, int>{};
  for (final p in past) {
    if (!known.contains('${ymd(p.date)}|${p.lesson.key}')) unmarked[p.lesson.lesson.subject] = (unmarked[p.lesson.lesson.subject] ?? 0) + 1;
  }
  final names = {...counts.keys, ...unmarked.keys, for (final e in cards.entries) if (e.value.extraMisses > 0 || e.value.missLimit > 0) e.key};
  final subjects = [
    for (final name in names)
      SubjectMisses(
        subject: name,
        present: counts[name]?[Visit.present] ?? 0,
        absent: counts[name]?[Visit.absent] ?? 0,
        cancelled: counts[name]?[Visit.cancelled] ?? 0,
        unmarked: unmarked[name] ?? 0,
        extra: cardOf(cards, name).extraMisses,
        limit: cardOf(cards, name).missLimit,
      ),
  ]..sort((a, b) => a.total != b.total ? b.total - a.total : compareSubjects(a.subject, b.subject));
  return MissesSummary(subjects);
}

int compareSubjects(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());
