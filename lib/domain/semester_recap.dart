import 'attendance.dart';
import 'campus_places.dart';
import 'exam_topics.dart';
import 'schedule.dart';
import 'session_result.dart';
import 'study_log.dart';
import 'time_utils.dart';

class SemesterRecap {
  const SemesterRecap({required this.pairs, required this.minutes, required this.days, required this.subject, required this.subjectPairs, required this.busiest, required this.busiestPairs, required this.early, required this.walked, required this.teacher, required this.teacherPairs, required this.room, required this.roomPairs, required this.missed, required this.attended, required this.tickets, required this.studied, required this.average, required this.credits});
  final int pairs;
  final int minutes;
  final int days;
  final String subject;
  final int subjectPairs;
  final DateTime? busiest;
  final int busiestPairs;
  final int early;
  final int walked;
  final String teacher;
  final int teacherPairs;
  final String room;
  final int roomPairs;
  final int missed;
  final int attended;
  final int tickets;
  final int studied;
  final double? average;
  final int credits;

  bool get empty => pairs == 0;
}

(String, int) _top(Map<String, int> counts) {
  var best = '';
  var value = 0;
  for (final e in counts.entries) {
    if (e.value > value) (best, value) = (e.key, e.value);
  }
  return (best, value);
}

SemesterRecap semesterRecap({required List<DayLesson> Function(DateTime day) items, required String? semesterStart, required DateTime today, required int minute, List<LessonMark> marks = const [], List<ExamTopic> topics = const [], List<StudyEntry> study = const [], List<ResultRow> results = const []}) {
  final past = pastLessons(items: items, semesterStart: semesterStart, today: today, minute: minute);
  final byDay = <DateTime, List<DayLesson>>{};
  final subjects = <String, int>{}, teachers = <String, int>{}, rooms = <String, int>{};
  var minutes = 0;
  final slots = <String>{};
  for (final p in past) {
    byDay.putIfAbsent(p.date, () => []).add(p.lesson);
    if (!slots.add('${ymd(p.date)}|${p.lesson.num}')) continue;
    minutes += p.lesson.bell.endMinutes - p.lesson.bell.startMinutes;
    final lesson = p.lesson.lesson;
    subjects[lesson.subject] = (subjects[lesson.subject] ?? 0) + 1;
    for (final t in lesson.teachers) {
      teachers[t.name] = (teachers[t.name] ?? 0) + 1;
    }
    for (final r in lesson.rooms) {
      if (!r.placeholder) rooms[r.label] = (rooms[r.label] ?? 0) + 1;
    }
  }
  DateTime? busiest;
  var busiestPairs = 0, early = 0, walked = 0;
  for (final e in byDay.entries) {
    final nums = {for (final it in e.value) it.num}.toList()..sort();
    if (nums.length > busiestPairs) (busiest, busiestPairs) = (e.key, nums.length);
    if (e.value.any((it) => it.bell.startMinutes <= 8 * 60 + 15)) early++;
    walked += walkedMeters(e.value);
  }
  final from = semesterStart ?? '';
  final own = [for (final m in marks) if (m.date.compareTo(from) >= 0) m];
  final (subject, subjectPairs) = _top(subjects);
  final (teacher, teacherPairs) = _top(teachers);
  final (room, roomPairs) = _top(rooms);
  final totals = SessionTotals(results);
  return SemesterRecap(
    pairs: slots.length,
    minutes: minutes,
    days: byDay.length,
    subject: subject,
    subjectPairs: subjectPairs,
    busiest: busiest,
    busiestPairs: busiestPairs,
    early: early,
    walked: walked,
    teacher: teacher,
    teacherPairs: teacherPairs,
    room: room,
    roomPairs: roomPairs,
    missed: own.where((m) => m.visit == Visit.absent).length,
    attended: own.where((m) => m.visit == Visit.present).length,
    tickets: topics.where((t) => t.done).length,
    studied: study.where((e) => e.date.compareTo(from) >= 0).fold(0, (sum, e) => sum + e.minutes),
    average: totals.actual,
    credits: totals.creditsPassed,
  );
}
