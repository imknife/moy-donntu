import 'models.dart' show Lesson;
import 'study_plan.dart' show subjectKey;
import 'time_utils.dart';

class Student {
  const Student({required this.id, required this.name, this.subgroup = 0});
  final String id;
  final String name;
  final int subgroup;

  Student copyWith({String? name, int? subgroup}) => Student(id: id, name: name ?? this.name, subgroup: subgroup ?? this.subgroup);

  factory Student.fromJson(Map<String, dynamic> j) => Student(id: j['id'] as String, name: j['name'] as String, subgroup: j['sub'] as int? ?? 0);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, if (subgroup != 0) 'sub': subgroup};
}

const labAccepted = '+';
const labRework = 'r';
const labStates = [labAccepted, '5', '4', '3', labRework];
const labLabel = {labAccepted: 'Принята', '5': 'Принята на 5', '4': 'Принята на 4', '3': 'Принята на 3', labRework: 'На доработке'};

bool labDone(String? state) => state != null && state != labRework;

const visitAbsent = 'n';
const visitLate = 'l';
const visitExcused = 'e';
const seatLabel = {visitAbsent: 'Не был', visitLate: 'Опоздал', visitExcused: 'Уважительная причина'};

const finalCredit = 'z';
const finalFail = 'x';
const finalAbsent = 'n';
const finalLabel = {finalCredit: 'Зачтено', finalFail: 'Не зачтено', finalAbsent: 'Неявка', '5': '5', '4': '4', '3': '3', '2': '2'};

bool finalPassed(String? value) => value != null && value != finalFail && value != finalAbsent && value != '2';

typedef Marks = Map<String, String>;

Map<String, Marks> _nested(Object? raw) => {for (final e in ((raw as Map?) ?? const {}).entries) e.key as String: (e.value as Map).cast<String, String>()};

Marks _with(Marks marks, String key, String? value) {
  final next = {...marks};
  value == null || value.isEmpty ? next.remove(key) : next[key] = value;
  return next;
}

class ClassLog {
  const ClassLog({this.subject = '', this.group = '', this.labs = 0, this.exam, this.added = false, this.labMarks = const {}, this.visits = const {}, this.finals = const {}, this.notes = const {}, this.admits = const {}, this.photos = const []});
  final String subject;
  final String group;
  final int labs;
  final bool? exam;
  final bool added;
  final Map<String, Marks> labMarks;
  final Map<String, Marks> visits;
  final Marks finals;
  final Marks notes;
  final Marks admits;
  final List<String> photos;

  ClassLog copyWith({int? labs, bool? exam, bool? added, Map<String, Marks>? labMarks, Map<String, Marks>? visits, Marks? finals, Marks? notes, Marks? admits, List<String>? photos}) => ClassLog(
        subject: subject,
        group: group,
        labs: (labs ?? this.labs).clamp(0, 30),
        exam: exam ?? this.exam,
        added: added ?? this.added,
        labMarks: labMarks ?? this.labMarks,
        visits: visits ?? this.visits,
        finals: finals ?? this.finals,
        notes: notes ?? this.notes,
        admits: admits ?? this.admits,
        photos: photos ?? this.photos,
      );

  bool get blank => labMarks.isEmpty && visits.isEmpty && finals.isEmpty && notes.isEmpty && admits.isEmpty && photos.isEmpty;

  String? lab(String student, int number) => labMarks[student]?['$number'];

  ClassLog withLab(Iterable<String> students, int number, String? state) => copyWith(labMarks: {
        ...labMarks,
        for (final s in students) s: _with(labMarks[s] ?? const {}, '$number', state),
      });

  bool checked(String lesson) => visits.containsKey(lesson);

  ClassLog withVisit(String lesson, String student, String? state) => copyWith(visits: {...visits, lesson: _with(visits[lesson] ?? const {}, student, state)});

  ClassLog withCheck(String lesson) => copyWith(visits: {...visits, lesson: const {}});

  ClassLog withoutCheck(String lesson) => copyWith(visits: {...visits}..remove(lesson));

  ClassLog withFinal(Iterable<String> students, String? value) => copyWith(finals: students.fold<Marks>(finals, (all, s) => _with(all, s, value)));

  ClassLog withNote(String student, String text) => copyWith(notes: _with(notes, student, text.trim()));

  ClassLog withAdmit(String student, bool? value) => copyWith(admits: _with(admits, student, value == null ? null : (value ? 'y' : 'n')));

  int labsDone(String student) => [for (var i = 1; i <= labs; i++) if (labDone(lab(student, i))) i].length;

  int doneBy(int number, Iterable<Student> students) => students.where((s) => labDone(lab(s.id, number))).length;

  int missed(String student) => visits.values.where((v) => v[student] == visitAbsent).length;

  bool admitted(String student) => switch (admits[student]) { 'y' => true, 'n' => false, _ => labsDone(student) >= labs };

  List<int> debts(String student) => [for (var i = 1; i <= labs; i++) if (!labDone(lab(student, i))) i];

  factory ClassLog.fromJson(Map<String, dynamic> j) => ClassLog(
        subject: j['subject'] as String? ?? '',
        group: j['group'] as String? ?? '',
        labs: j['labs'] as int? ?? 0,
        exam: j['exam'] as bool?,
        added: j['added'] as bool? ?? false,
        labMarks: _nested(j['labMarks']),
        visits: _nested(j['visits']),
        finals: ((j['finals'] as Map?) ?? const {}).cast<String, String>(),
        notes: ((j['notes'] as Map?) ?? const {}).cast<String, String>(),
        admits: ((j['admits'] as Map?) ?? const {}).cast<String, String>(),
        photos: ((j['photos'] as List?) ?? const []).cast<String>(),
      );

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'group': group,
        if (labs > 0) 'labs': labs,
        'exam': ?exam,
        if (added) 'added': true,
        if (labMarks.isNotEmpty) 'labMarks': labMarks,
        if (visits.isNotEmpty) 'visits': visits,
        if (finals.isNotEmpty) 'finals': finals,
        if (notes.isNotEmpty) 'notes': notes,
        if (admits.isNotEmpty) 'admits': admits,
        if (photos.isNotEmpty) 'photos': photos,
      };
}

class Journal {
  const Journal({this.rosters = const {}, this.classes = const {}});
  static const empty = Journal();
  final Map<String, List<Student>> rosters;
  final Map<String, ClassLog> classes;

  static String idOf(String subject, String group) => '$group|${subjectKey(subject)}';

  List<Student> roster(String group) => rosters[group] ?? const [];

  ClassLog of(String subject, String group) => classes[idOf(subject, group)] ?? ClassLog(subject: subject, group: group);

  Journal withClass(ClassLog log) => Journal(rosters: rosters, classes: {...classes, idOf(log.subject, log.group): log});

  Journal withoutClass(String subject, String group) => Journal(rosters: rosters, classes: {...classes}..remove(idOf(subject, group)));

  Journal withRoster(String group, List<Student> students) {
    final keep = {for (final s in students) s.id};
    final gone = {for (final s in roster(group)) if (!keep.contains(s.id)) s.id};
    Marks clean(Marks m) => {for (final e in m.entries) if (!gone.contains(e.key)) e.key: e.value};
    return Journal(
      rosters: {...rosters, group: students}..removeWhere((_, v) => v.isEmpty),
      classes: gone.isEmpty
          ? classes
          : {
              for (final e in classes.entries)
                e.key: e.value.group != group
                    ? e.value
                    : e.value.copyWith(
                        labMarks: {for (final m in e.value.labMarks.entries) if (!gone.contains(m.key)) m.key: m.value},
                        visits: {for (final v in e.value.visits.entries) v.key: clean(v.value)},
                        finals: clean(e.value.finals),
                        notes: clean(e.value.notes),
                        admits: clean(e.value.admits),
                      ),
            },
    );
  }

  factory Journal.fromJson(Map<String, dynamic> j) => Journal(
        rosters: {for (final e in ((j['rosters'] as Map?) ?? const {}).entries) e.key as String: [for (final s in e.value as List) Student.fromJson(s as Map<String, dynamic>)]},
        classes: {for (final e in ((j['classes'] as Map?) ?? const {}).entries) e.key as String: ClassLog.fromJson(e.value as Map<String, dynamic>)},
      );

  Map<String, dynamic> toJson() => {
        'rosters': {for (final e in rosters.entries) e.key: [for (final s in e.value) s.toJson()]},
        'classes': {for (final e in classes.entries) e.key: e.value.toJson()},
      };
}

final _number = RegExp(r'^\s*\d{1,3}\s*[.)\]:;,\t-]*\s*');
final _shape = RegExp(r'^[А-ЯЁA-ZІЇЄҐ][а-яёa-zіїєґА-ЯЁA-Z]*(?:-[А-ЯЁA-Z][а-яёa-z]+)*\.?(?:\s+[А-ЯЁA-ZІЇЄҐ][^\s\d]*){0,3}$');

List<String> parseRoster(String text) {
  final found = <String>[];
  for (final raw in text.replaceAll('\uFEFF', '').split(RegExp(r'[\r\n]+'))) {
    final cells = raw.replaceFirst(_number, '').split(RegExp(r'[\t;,]')).map((c) => c.replaceAll('"', '').replaceAll(RegExp(r'\s+'), ' ').trim()).where((c) => c.isNotEmpty).toList();
    if (cells.isEmpty) continue;
    var name = cells.firstWhere((c) => _shape.hasMatch(c) && c.contains(' '), orElse: () => '');
    final words = cells.takeWhile((c) => _shape.hasMatch(c) && !c.contains(' ')).take(3).toList();
    if (name.isEmpty) name = words.join(' ');
    if (name.length < 2 || RegExp(r'^(ФИО|Фамилия|Студент|Группа|Список)', caseSensitive: false).hasMatch(name)) continue;
    if (!found.contains(name)) found.add(name);
  }
  final full = [for (final n in found) if (n.contains(' ')) n];
  return full.isEmpty ? found : full;
}

typedef TeachClass = ({String subject, String group, Set<String> kinds});

List<TeachClass> teachClasses(List<Lesson> lessons, Journal journal) {
  final out = <String, TeachClass>{};
  for (final l in lessons) {
    for (final g in l.stream) {
      final id = Journal.idOf(l.subject, g.code);
      final known = out[id];
      out[id] = (subject: known?.subject ?? l.subject, group: g.code, kinds: {...?known?.kinds, l.kind});
    }
  }
  for (final e in journal.classes.entries) {
    if (e.value.subject.isNotEmpty && (e.value.added || !e.value.blank)) out.putIfAbsent(e.key, () => (subject: e.value.subject, group: e.value.group, kinds: const {}));
  }
  return out.values.toList()..sort((a, b) => a.group != b.group ? a.group.compareTo(b.group) : a.subject.compareTo(b.subject));
}

String _nameKey(String name) => name.toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'\s+'), ' ').trim();

List<Student> mergeRoster(List<Student> old, List<String> names, String Function() id) {
  final known = {for (final s in old) _nameKey(s.name): s};
  final seen = <String>{};
  return sortStudents([for (final n in names) if (seen.add(_nameKey(n))) known[_nameKey(n)] ?? Student(id: id(), name: n)]);
}

List<Student> sortStudents(List<Student> list) => [...list]..sort((a, b) => _nameKey(a.name).compareTo(_nameKey(b.name)));

String shortStudent(String name) {
  final parts = name.split(' ');
  if (parts.length < 2) return name;
  return '${parts.first} ${parts.skip(1).take(2).map((p) => p.endsWith('.') ? p : '${p[0]}.').join(' ')}';
}

typedef ClassStats = ({int students, int labPercent, int visitPercent, int admitted, int finals, int passed});

ClassStats classStats(ClassLog log, List<Student> students) {
  final count = students.length;
  final labs = count * log.labs;
  final done = students.fold(0, (n, s) => n + log.labsDone(s.id));
  final seats = count * log.visits.length;
  final missed = students.fold(0, (n, s) => n + log.visits.values.where((v) => v[s.id] == visitAbsent || v[s.id] == visitExcused).length);
  return (
    students: count,
    labPercent: labs == 0 ? 0 : (done * 100 / labs).round(),
    visitPercent: seats == 0 ? 0 : ((seats - missed) * 100 / seats).round(),
    admitted: students.where((s) => log.admitted(s.id)).length,
    finals: students.where((s) => log.finals[s.id] != null).length,
    passed: students.where((s) => finalPassed(log.finals[s.id])).length,
  );
}

String debtorsText(ClassLog log, List<Student> students) {
  final lines = [
    for (final s in students)
      if (log.debts(s.id) case final debts when debts.isNotEmpty) '${shortStudent(s.name)}: ${debts.length == 1 ? 'лабораторная' : 'лабораторные'} ${debts.join(', ')}',
  ];
  return ['${log.subject}, ${log.group}', if (lines.isEmpty) 'Все лабораторные сданы' else ...['Не сдано:', ...lines]].join('\n');
}

String finalsText(ClassLog log, List<Student> students, {required bool exam}) => [
      '${log.subject}, ${log.group}',
      exam ? 'Экзамен' : 'Зачёт',
      for (final (i, s) in students.indexed) '${i + 1}. ${s.name}: ${finalLabel[log.finals[s.id]]?.toLowerCase() ?? (log.admitted(s.id) ? 'допущен' : 'нет допуска')}',
    ].join('\n');

String _cell(String value) => value.contains(RegExp(r'[;"\n]')) ? '"${value.replaceAll('"', '""')}"' : value;

String journalCsv(ClassLog log, List<Student> students) {
  final lessons = log.visits.keys.toList()..sort();
  String day(String key) {
    final date = parseYmd(key.split('#').first);
    return date == null ? key : '${'${date.day}'.padLeft(2, '0')}.${'${date.month}'.padLeft(2, '0')}';
  }

  final rows = [
    ['№', 'Студент', 'Подгруппа', for (var i = 1; i <= log.labs; i++) 'Лаб $i', 'Сдано', for (final l in lessons) day(l), 'Пропусков', 'Допуск', 'Итог', 'Заметка'],
    for (final (i, s) in students.indexed)
      [
        '${i + 1}',
        s.name,
        s.subgroup == 0 ? '' : '${s.subgroup}',
        for (var n = 1; n <= log.labs; n++) switch (log.lab(s.id, n)) { null => '', labRework => 'доработка', final v => v },
        '${log.labsDone(s.id)}',
        for (final l in lessons) switch (log.visits[l]?[s.id]) { visitAbsent => 'н', visitLate => 'оп', visitExcused => 'ув', _ => '' },
        '${log.missed(s.id)}',
        log.admitted(s.id) ? 'да' : 'нет',
        finalLabel[log.finals[s.id]]?.toLowerCase() ?? '',
        log.notes[s.id] ?? '',
      ],
  ];
  return '\uFEFF${rows.map((r) => r.map(_cell).join(';')).join('\r\n')}\r\n';
}
