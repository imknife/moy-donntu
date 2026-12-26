import 'time_utils.dart';

const topicLimit = 150;

const answerLimit = 4000;

const topicMinutes = 30;

const reviewSteps = [1, 2, 4, 7, 14];

const reviewReturn = 3;

class ExamTopic {
  const ExamTopic({required this.id, required this.subject, required this.title, this.done = false, this.answer = '', this.level = 0, this.due});
  final String id;
  final String subject;
  final String title;
  final bool done;
  final String answer;
  final int level;
  final String? due;

  ExamTopic toggled() => done ? copyWith(done: false, level: 0, clearDue: true) : copyWith(done: true);

  ExamTopic copyWith({String? title, bool? done, String? answer, int? level, String? due, bool clearDue = false}) => ExamTopic(
        id: id,
        subject: subject,
        title: title ?? this.title,
        done: done ?? this.done,
        answer: answer ?? this.answer,
        level: level ?? this.level,
        due: clearDue ? null : (due ?? this.due),
      );

  ExamTopic rated(bool knows, DateTime today) => knows
      ? copyWith(done: true, level: (level + 1).clamp(1, reviewSteps.length), due: ymd(addDays(today, reviewSteps[level.clamp(0, reviewSteps.length - 1)])))
      : copyWith(done: false, level: 0, due: ymd(today));

  bool dueOn(DateTime today) => !done || (due != null && due!.compareTo(ymd(today)) <= 0);

  factory ExamTopic.fromJson(Map<String, dynamic> j) => ExamTopic(
        id: j['id'] as String,
        subject: j['subject'] as String,
        title: j['title'] as String,
        done: j['done'] as bool? ?? false,
        answer: j['answer'] as String? ?? '',
        level: (j['level'] as num?)?.toInt() ?? 0,
        due: j['due'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'title': title,
        if (done) 'done': true,
        if (answer.isNotEmpty) 'answer': answer,
        if (level > 0) 'level': level,
        if (due != null) 'due': due,
      };
}

final _bullet = RegExp(r'^\s*(?:[-–—•*]|\d{1,3}[.)])\s*');

List<String> topicLines(String text) => [
      for (final line in text.split('\n'))
        if (line.replaceFirst(_bullet, '').trim() case final title when title.isNotEmpty) title.length > topicLimit ? title.substring(0, topicLimit).trimRight() : title,
    ];

List<ExamTopic> topicsOf(List<ExamTopic> all, String subject) => [for (final t in all) if (t.subject == subject) t];

List<ExamTopic> addTopics(List<ExamTopic> all, String subject, String text, String idBase) {
  final known = {for (final t in all) if (t.subject == subject) t.title.toLowerCase()};
  final out = [...all];
  var index = 0;
  for (final title in topicLines(text)) {
    if (known.add(title.toLowerCase())) out.add(ExamTopic(id: '$idBase-${index++}', subject: subject, title: title));
  }
  return out;
}

int readiness(List<ExamTopic> topics) => topics.isEmpty ? 0 : (topics.where((t) => t.done).length * 100 / topics.length).round();

String topicsText(String subject, List<ExamTopic> topics) => ['$subject, билеты', for (final (i, t) in topics.indexed) '${i + 1}. ${t.title}'].join('\n');

List<ExamTopic> reviewQueue(List<ExamTopic> topics, DateTime today) {
  final waiting = [for (final t in topics) if (t.dueOn(today)) t];
  return [for (final t in waiting) if (!t.done) t, for (final t in waiting) if (t.done) t];
}

List<String> afterAnswer(List<String> queue, bool knows) {
  if (queue.isEmpty) return const [];
  final rest = queue.sublist(1);
  if (knows) return rest;
  final at = rest.length < reviewReturn ? rest.length : reviewReturn;
  return [...rest.take(at), queue.first, ...rest.skip(at)];
}

typedef PlanDay = ({DateTime date, List<ExamTopic> topics});

List<PlanDay> studyPlan(List<ExamTopic> topics, DateTime today, DateTime exam) {
  final open = [for (final t in topics) if (!t.done) t];
  final days = daysBetween(today, exam);
  if (open.isEmpty || days <= 0) return const [];
  final byDay = <int, List<ExamTopic>>{};
  for (var i = 0; i < open.length; i++) {
    byDay.putIfAbsent(open.length >= days ? i * days ~/ open.length : i, () => []).add(open[i]);
  }
  return [for (final e in byDay.entries) (date: addDays(today, e.key), topics: e.value)];
}
