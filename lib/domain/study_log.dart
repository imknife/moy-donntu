import 'exam_topics.dart';
import 'time_utils.dart';

const focusMinutes = 25;

const restMinutes = 5;

class StudyEntry {
  const StudyEntry({required this.date, required this.subject, required this.minutes});
  final String date;
  final String subject;
  final int minutes;

  factory StudyEntry.fromJson(Map<String, dynamic> j) => StudyEntry(date: j['date'] as String, subject: j['subject'] as String? ?? '', minutes: (j['minutes'] as num).toInt());

  Map<String, dynamic> toJson() => {'date': date, 'subject': subject, 'minutes': minutes};
}

List<StudyEntry> logStudy(List<StudyEntry> all, DateTime day, String subject, int minutes) {
  if (minutes <= 0) return all;
  final date = ymd(day);
  final had = all.where((e) => e.date == date && e.subject == subject).fold(0, (sum, e) => sum + e.minutes);
  return [for (final e in all) if (e.date != date || e.subject != subject) e, StudyEntry(date: date, subject: subject, minutes: had + minutes)];
}

int studiedOn(List<StudyEntry> all, DateTime day) => all.where((e) => e.date == ymd(day)).fold(0, (sum, e) => sum + e.minutes);

int studiedFor(List<StudyEntry> all, String subject) => all.where((e) => e.subject == subject).fold(0, (sum, e) => sum + e.minutes);

class FocusRun {
  const FocusRun({required this.subject, required this.start, required this.end, this.rest = false});
  final String subject;
  final int start;
  final int end;
  final bool rest;

  bool over(int now) => now >= end;

  int minutesBy(int now) => rest ? 0 : ((now < end ? now : end) - start) ~/ 60000;

  static FocusRun? parse(Map<String, dynamic>? j) =>
      j == null || j['start'] is! num || j['end'] is! num ? null : FocusRun(subject: j['subject'] as String? ?? '', start: (j['start'] as num).toInt(), end: (j['end'] as num).toInt(), rest: j['rest'] as bool? ?? false);

  Map<String, dynamic> toJson() => {'subject': subject, 'start': start, 'end': end, 'rest': rest};
}

const mockSize = 2;

const mockMinutes = 30;

class AskedQuestion {
  const AskedQuestion({required this.id, required this.subject, required this.date, required this.text});
  final String id;
  final String subject;
  final String date;
  final String text;

  factory AskedQuestion.fromJson(Map<String, dynamic> j) => AskedQuestion(id: j['id'] as String, subject: j['subject'] as String, date: j['date'] as String? ?? '', text: j['text'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'subject': subject, 'date': date, 'text': text};
}

List<AskedQuestion> askedFor(List<AskedQuestion> all, String subject) => [for (final a in all) if (a.subject == subject) a];

String askedText(String subject, List<AskedQuestion> list) => ['$subject: что спрашивали', for (final (i, a) in list.indexed) '${i + 1}. ${a.text}'].join('\n');

ExamTopic? ticketOfDay(List<ExamTopic> topics, DateTime day) {
  final queue = reviewQueue(topics, day);
  final pool = queue.isEmpty ? topics : queue;
  return pool.isEmpty ? null : pool[daysBetween(DateTime.utc(2026), day) % pool.length];
}
