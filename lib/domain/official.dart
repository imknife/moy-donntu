import 'ace.dart';
import 'grades.dart';
import 'session_result.dart';
import 'time_utils.dart';

String isoDate(String? value) {
  final text = value ?? '';
  final dotted = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})').firstMatch(text);
  if (dotted != null) return '${dotted[3]}-${dotted[2]}-${dotted[1]}';
  return RegExp(r'^\d{4}-\d{2}-\d{2}').firstMatch(text)?[0] ?? '';
}

final _denied = RegExp(r'не\s*зач|неуд|не\s*яв|не\s*доп', caseSensitive: false);

int? officialMark(ZachRow row, String kind) {
  final text = row.mark.trim();
  if (text.isEmpty) return null;
  final failed = _denied.hasMatch(text) || row.markNumber == 2;
  if (kind == 'credit') return failed ? 0 : 1;
  if (failed) return 2;
  return hasGrade(row) ? row.markNumber : null;
}

bool _sameForm(ZachRow row, String kind) => RegExp(kind == 'credit' ? r'зач[её]т' : 'экзамен', caseSensitive: false).hasMatch(row.controlForm);

ExamResult? officialResult(ZachBook book, String subject, String kind) {
  final sem = book.currentSem;
  final rows = [for (final row in rowsForSubject(book, subject)) if ((sem == null || row.sem == sem) && _sameForm(row, kind)) row];
  if ({for (final row in rows) normalText(row.dis)}.length > 1) return null;
  for (final row in rows) {
    final mark = officialMark(row, kind);
    if (mark != null) return ExamResult(subject: subject, kind: kind, mark: mark, date: isoDate(row.dateExam), official: true);
  }
  return null;
}

List<ExamResult> officialResults(ZachBook book, Iterable<({String subject, String kind})> session) => [
      for (final x in session.toSet())
        ?officialResult(book, x.subject, x.kind),
    ];

String markKey(ZachRow row) => '${row.sem}|${row.controlForm}|${row.dis}';

Map<String, String> currentMarks(ZachBook book) => {
      for (final row in book.rows)
        if ((book.currentSem == null || row.sem == book.currentSem) && row.mark.trim().isNotEmpty) markKey(row): row.mark.trim(),
    };

class OfficialPass {
  const OfficialPass({required this.subject, required this.type, required this.date, required this.hours, required this.value});
  final String subject;
  final String type;
  final String date;
  final int hours;
  final String value;

  bool get late => value.toUpperCase().startsWith('О');

  bool get excused => value.toUpperCase().startsWith('Б') || value.toUpperCase().startsWith('У');

  String get label => switch (value.toUpperCase()) {
        final v when v.startsWith('О') => 'Опоздание',
        final v when v.startsWith('Б') => 'По болезни',
        final v when v.startsWith('У') => 'Уважительная',
        _ => 'Пропуск',
      };

  factory OfficialPass.fromJson(Map<String, dynamic> j) => OfficialPass(
        subject: j['subject'] as String? ?? '',
        type: j['type'] as String? ?? '',
        date: j['date'] as String? ?? '',
        hours: (j['hours'] as num?)?.toInt() ?? 1,
        value: j['value'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'subject': subject, 'type': type, 'date': date, 'hours': hours, 'value': value};
}

class PassJournal {
  const PassJournal({required this.items, this.percent, this.totalHours, this.excusedHours, this.plainHours, this.loadedAt = 0});
  final List<OfficialPass> items;
  final int? excusedHours;
  final int? plainHours;
  final num? percent;
  final int? totalHours;
  final int loadedAt;

  int get hours => items.where((p) => !p.late).fold(0, (sum, p) => sum + p.hours);

  factory PassJournal.fromJson(Map<String, dynamic> j) => PassJournal(
        items: [for (final p in (j['items'] as List? ?? const [])) OfficialPass.fromJson((p as Map).cast<String, dynamic>())],
        percent: j['percent'] as num?,
        totalHours: (j['totalHours'] as num?)?.toInt(),
        excusedHours: (j['excusedHours'] as num?)?.toInt(),
        plainHours: (j['plainHours'] as num?)?.toInt(),
        loadedAt: (j['loadedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {'items': [for (final p in items) p.toJson()], 'percent': percent, 'totalHours': totalHours, 'excusedHours': excusedHours, 'plainHours': plainHours, 'loadedAt': loadedAt};
}

String plainDiscipline(String name) => name.replaceFirst(RegExp(r',?\s*п/г\s*\d+\s*$', caseSensitive: false), '').trim();

List<OfficialPass> groupPasses(Iterable<Map<String, dynamic>> raw) {
  final out = <String, OfficialPass>{};
  for (final x in raw) {
    final value = '${x['value'] ?? ''}'.trim();
    final date = isoDate('${x['date'] ?? ''}');
    if (value.isEmpty || date.isEmpty) continue;
    final subject = plainDiscipline('${x['dis'] ?? ''}');
    final type = '${x['type'] ?? ''}'.trim();
    final key = '$date|$subject|$type|$value';
    out[key] = OfficialPass(subject: subject, type: type, date: date, hours: (out[key]?.hours ?? 0) + 1, value: value);
  }
  return out.values.toList()..sort((a, b) => b.date.compareTo(a.date));
}

String passTypeLabel(String type) => switch (type.toLowerCase()) {
      final t when t.startsWith('лек') => 'Лекция',
      final t when t.startsWith('лаб') => 'Лабораторная',
      final t when t.startsWith('пр') => 'Практика',
      _ => type,
    };

String hoursLabel(int hours) => '$hours ${plural(hours, 'час', 'часа', 'часов')}';

({String subject, String word, String date})? gradeNews(AceFeedItem item) {
  if (item.kind != 'grade') return null;
  final m = RegExp(r'оценк[аи]\s*[«"]([^»"]+)[»"].*?по дисциплине\s*[«"]([^»"]+)[»"]', caseSensitive: false, dotAll: true).firstMatch(item.text);
  return m == null ? null : (subject: m[2]!.trim(), word: m[1]!.trim(), date: isoDate(RegExp(r'\d{2}\.\d{2}\.\d{4}').firstMatch(item.text)?[0] ?? item.date));
}
