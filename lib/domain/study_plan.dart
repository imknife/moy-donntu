import 'dart:convert';

import 'models.dart';
import 'planned.dart';

class PlanSubject {
  const PlanSubject({required this.semester, required this.name, required this.marks, required this.lectures, required this.labs, required this.practices, required this.hours, required this.units, required this.department, required this.group});
  final int semester;
  final String name;
  final String marks;
  final num lectures;
  final num labs;
  final num practices;
  final num hours;
  final num units;
  final String department;
  final String group;

  bool get exam => marks.contains('e');
  bool get credit => marks.contains('c') || marks.contains('g');
  bool get project => marks.contains('p');
  bool get coursework => marks.contains('w');
  bool get optional => group == 'o';
  bool get practice => group == 'p';
  bool get diploma => group == 'd';
  bool get choice => group.startsWith('v');

  int get order => switch (this) {
        _ when practice || diploma => 3,
        _ when optional => 4,
        _ when exam => 0,
        _ when project || coursework => 1,
        _ => 2,
      };

  List<String> get control => [
        if (exam) 'Экзамен',
        if (marks.contains('c')) 'Зачёт',
        if (marks.contains('g')) 'Зачёт с оценкой',
        if (project) 'Курсовой проект',
        if (coursework) 'Курсовая работа',
      ];
}

class StudyPlan {
  const StudyPlan(this.code, this.subjects);
  final String code;
  final List<PlanSubject> subjects;

  int get lastSemester => subjects.fold(0, (m, s) => s.semester > m ? s.semester : m);
  int get courses => (lastSemester + 1) ~/ 2;

  List<PlanSubject> semester(int number) {
    final list = [for (final s in subjects) if (s.semester == number) s];
    return list..sort((a, b) => a.order != b.order ? a.order.compareTo(b.order) : a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  PlanSubject? find(String subject, int semester) {
    final key = subjectKey(subject);
    PlanSubject? best;
    for (final s in subjects) {
      if (subjectKey(s.name) != key) continue;
      if (best == null || (s.semester - semester).abs() < (best.semester - semester).abs()) best = s;
    }
    return best;
  }

  List<PlanSubject> every(String subject) => [for (final s in subjects) if (subjectKey(s.name) == subjectKey(subject)) s]..sort((a, b) => a.semester.compareTo(b.semester));
}

typedef PlanTotals = ({int exams, int credits, int papers, num units});

PlanTotals planTotals(List<PlanSubject> subjects) {
  var exams = 0, credits = 0, papers = 0;
  num units = 0;
  final seen = <String>{};
  for (final s in subjects) {
    if (s.optional || (s.choice && !seen.add(s.group))) continue;
    if (s.exam) exams++;
    if (s.credit) credits++;
    if (s.project || s.coursework) papers++;
    units += s.units;
  }
  return (exams: exams, credits: credits, papers: papers, units: units);
}

class PlanBook {
  const PlanBook(this.plans, this.departments);
  static const empty = PlanBook({}, {});
  final Map<String, StudyPlan> plans;
  final Map<String, String> departments;

  factory PlanBook.parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final names = (j['subjects'] as List).cast<String>();
    return PlanBook({
      for (final e in (j['plans'] as Map<String, dynamic>).entries)
        e.key: StudyPlan(e.key, [
          for (final r in e.value as List)
            PlanSubject(semester: r[0] as int, name: names[r[1] as int], marks: r[2] as String, lectures: r[3] as num, labs: r[4] as num, practices: r[5] as num, hours: r[6] as num, units: r[7] as num, department: r[8] as String, group: r[9] as String),
        ]),
    }, (j['departments'] as Map<String, dynamic>).cast<String, String>());
  }

  StudyPlan? of(String group) {
    final code = planCode(group);
    final exact = plans[code];
    if (exact != null || code.isEmpty) return exact;
    final near = [for (final p in plans.keys) if (programOf(p) == programOf(code)) p]..sort((a, b) => (yearOf(a) - yearOf(code)).abs().compareTo((yearOf(b) - yearOf(code)).abs()));
    return near.isEmpty ? null : plans[near.first];
  }

  List<String> get codes => plans.keys.toList()
    ..sort((a, b) {
      final programs = programOf(a).compareTo(programOf(b));
      return programs != 0 ? programs : yearOf(b).compareTo(yearOf(a));
    });
}

final _groupShape = RegExp(r'^(.+)-(\d{2})');

String planCode(String group) => _groupShape.stringMatch(group) ?? '';

String programOf(String group) => _groupShape.firstMatch(group)?.group(1) ?? '';

int yearOf(String group) => 2000 + int.parse(_groupShape.firstMatch(group)?.group(2) ?? '0');

int semesterOf(String group, DateTime today) {
  final start = today.month >= 8 ? today.year : today.year - 1;
  final course = start - yearOf(group) + 1;
  final spring = today.month >= 2 && today.month < 8;
  return course * 2 - (spring ? 0 : 1);
}

String subjectKey(String subject) => subject.replaceFirst(RegExp(r'^\s*К[ПР](?=[\s"«])'), '').toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'[^a-zа-я0-9]'), '');

class SubjectTeacher {
  const SubjectTeacher(this.name, this.group);
  final String name;
  final String group;
}

typedef SubjectTeachers = Map<String, List<SubjectTeacher>>;

SubjectTeachers subjectTeachersOf(List<GroupPackage> packages) {
  final out = <String, List<SubjectTeacher>>{};
  void add(String subject, String name, String group) {
    final list = out.putIfAbsent(subjectKey(subject), () => []);
    if (name.isNotEmpty && !list.any((t) => t.name == name && t.group == group)) list.add(SubjectTeacher(name, group));
  }

  for (final p in packages) {
    for (final l in p.lessons) {
      for (final t in l.teachers) {
        add(l.subject, t.name, p.code);
      }
    }
    for (final e in p.planned) {
      if (!sessionKinds.contains(e.kind)) continue;
      for (final t in e.teachers) {
        add(e.subject, t, p.code);
      }
    }
  }
  return out;
}

typedef TeachersNow = ({List<String> names, String source});

TeachersNow teachersFor(SubjectTeachers all, String subject, String group) {
  final list = all[subjectKey(subject)] ?? const <SubjectTeacher>[];
  final tests = <bool Function(String)>[(g) => g == group, (g) => planCode(g) == planCode(group), (g) => programOf(g) == programOf(group)];
  for (final (i, test) in tests.indexed) {
    final names = {for (final t in list) if (test(t.group)) t.name}.toList();
    if (names.isEmpty) continue;
    final from = [for (final t in list) if (test(t.group)) planCode(t.group)].first;
    return (names: names, source: i < 2 ? '' : from);
  }
  return (names: const [], source: '');
}
