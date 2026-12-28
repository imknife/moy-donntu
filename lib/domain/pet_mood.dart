import 'deadline.dart';
import 'exam_topics.dart';
import 'session_result.dart';
import 'time_utils.dart';

enum PetMood { calm, sleepy, study, sorry }

enum PetCue { ticket, deadline, passed, failed }

class PetFacts {
  const PetFacts({this.known = 0, this.closed = 0, this.passed = 0, this.failed = 0});
  final int known;
  final int closed;
  final int passed;
  final int failed;

  factory PetFacts.of({required List<ExamTopic> topics, required List<Deadline> deadlines, required List<ExamResult> results}) => PetFacts(
        known: topics.where((t) => t.done).length,
        closed: deadlines.where((d) => d.done).length,
        passed: results.where((r) => !r.failed).length,
        failed: results.where((r) => r.failed).length,
      );
}

PetCue? petCue(PetFacts before, PetFacts after) {
  if (after.failed > before.failed) return PetCue.failed;
  if (after.passed > before.passed) return PetCue.passed;
  if (after.closed > before.closed) return PetCue.deadline;
  if (after.known > before.known) return PetCue.ticket;
  return null;
}

PetMood petMood({required int minute, required DateTime today, DateTime? exam, List<ExamResult> results = const []}) {
  if (minute < 6 * 60 || minute >= 23 * 60) return PetMood.sleepy;
  if (exam != null && daysBetween(today, exam) >= 0 && daysBetween(today, exam) <= 1) return PetMood.study;
  final since = ymd(addDays(today, -1));
  if (results.any((r) => r.failed && r.date.isNotEmpty && r.date.compareTo(since) >= 0)) return PetMood.sorry;
  return PetMood.calm;
}
