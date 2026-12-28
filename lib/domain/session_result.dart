class ExamResult {
  const ExamResult({required this.subject, required this.kind, required this.mark, this.date = '', this.official = false});
  final String date;
  final bool official;
  final String subject;
  final String kind;
  final int mark;

  String get id => '$kind|$subject';

  factory ExamResult.fromJson(Map<String, dynamic> j) => ExamResult(subject: j['subject'] as String, kind: j['kind'] as String? ?? 'exam', mark: (j['mark'] as num).toInt(), date: j['date'] as String? ?? '', official: j['official'] as bool? ?? false);

  bool get failed => kind == 'credit' ? mark == 0 : mark == 2;

  bool covers(String day) => !failed || date.isEmpty || date.compareTo(day) >= 0;

  Map<String, dynamic> toJson() => {'subject': subject, 'kind': kind, 'mark': mark, if (date.isNotEmpty) 'date': date, if (official) 'official': true};
}

const examMarks = [5, 4, 3, 2];

const creditMarks = [1, 0];

String markLabel(String kind, int mark) => kind == 'credit' ? (mark == 1 ? 'Зачтено' : 'Не зачтено') : '$mark';

class ResultRow {
  const ResultRow({required this.subject, required this.kind, required this.past, this.mark});
  final String subject;
  final String kind;
  final bool past;
  final int? mark;
}

double? averageMark(Iterable<ResultRow> rows) {
  final marks = [for (final r in rows) if (r.kind == 'exam' && r.mark != null) r.mark!];
  return marks.isEmpty ? null : marks.reduce((a, b) => a + b) / marks.length;
}

class SessionTotals {
  SessionTotals(this.rows);
  final List<ResultRow> rows;

  double? get actual => averageMark(rows.where((r) => r.past));

  double? get forecast => averageMark(rows);

  bool get guessing => rows.any((r) => !r.past && r.mark != null && r.kind == 'exam');

  int get creditsPassed => rows.where((r) => r.kind == 'credit' && r.past && r.mark == 1).length;

  int get credits => rows.where((r) => r.kind == 'credit').length;

  List<ResultRow> get waiting => [for (final r in rows) if (r.past && r.mark == null) r];
}
