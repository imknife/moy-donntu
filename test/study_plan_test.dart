import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_lab/domain/holidays.dart';
import 'package:flutter_lab/domain/study_plan.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final book = PlanBook.parse(File('assets/seed/plans.json').readAsStringSync());
  final packages = loadSeedPackages();
  final session = readSeed().sessionBook;
  final winter = DateTime.utc(2026, 12, 28);
  setUpAll(loadFonts);

  test('курс и семестр считаются из набора и даты', () {
    expect(semesterOf('ПИ-25а', winter), 3);
    expect(semesterOf('ПИ-25а', DateTime.utc(2027, 1, 20)), 3);
    expect(semesterOf('ПИ-25а', DateTime.utc(2027, 2, 8)), 4);
    expect(semesterOf('ПИ-25а', DateTime.utc(2027, 9, 1)), 5);
    expect(semesterOf('ИИм-26', winter), 1);
  });

  test('план находится у каждой группы, без своего плана берётся соседний набор', () {
    for (final p in packages) {
      expect(book.of(p.code), isNotNull, reason: p.code);
    }
    expect(book.of('ПИ-25а')!.code, 'ПИ-25');
    expect(book.of('ИНФм-26')!.code, 'ИНФм-25');
    expect(book.of(''), isNull);
    expect(book.departments['4805'], contains('Программная инженерия'));
  });

  test('экзамены и зачёты плана совпадают с сессией', () {
    var checked = 0, missed = 0;
    for (final e in session.groups.entries) {
      final plan = book.plans[planCode(e.key)];
      if (plan == null) continue;
      final subjects = {for (final s in plan.semester(semesterOf(e.key, winter))) subjectKey(s.name): s};
      for (final x in e.value) {
        if (x.kind != 'exam' && x.kind != 'credit') continue;
        checked++;
        final s = subjects[subjectKey(x.subject)];
        if (s == null || (x.kind == 'exam' ? !s.exam : !s.credit)) missed++;
      }
    }
    expect(checked, greaterThan(450));
    expect(missed, lessThanOrEqualTo(2));
  });

  test('итоги семестра не считают предмет по выбору дважды', () {
    final spring = book.of('ПИ-25а')!.semester(4);
    final totals = planTotals(spring);
    expect(totals.exams, 5);
    expect(totals.papers, 1);
    expect(totals.credits, 5);
    expect(spring.first.exam, isTrue);
    expect(spring.last.optional, isTrue);
  });

  test('преподаватель берётся у своей группы, потом у старших курсов', () {
    final all = subjectTeachersOf([for (final p in packages) session.apply(p)]);
    final own = teachersFor(all, 'Архитектура операционных систем', 'ПИ-25а');
    final now = teachersFor(all, 'Теория алгоритмов и формальных языков', 'ПИ-25а');
    expect(now.names, isNotEmpty);
    expect(now.source, '');
    expect(own.names.isEmpty || own.source.startsWith('ПИ-'), isTrue);
    final later = teachersFor(all, 'Операционные системы', 'ПИ-25а');
    expect(later.names, isNotEmpty);
    expect(later.source, 'ПИ-24');
    expect(subjectKey('КП "Операционные системы"'), subjectKey('Операционные системы'));
  });

  test('праздники 2027 года и длина отдыха', () {
    final spans = restSpans(publicHolidays, winter);
    String show(RestSpan s) => '${ymd(s.from)} ${s.days}';
    expect(spans.map(show), ['2026-12-31 11', '2027-02-20 4', '2027-03-06 3', '2027-05-01 4', '2027-05-08 4', '2027-06-12 3', '2027-06-19 3', '2027-09-30 1', '2027-11-04 4', '2027-12-31 3']);
    expect(spans.first.name, 'Новогодние каникулы, Рождество');
    expect(spans[1].name, 'День защитника Отечества');
    for (final p in packages) {
      if (p.calendar != null) expect(p.calendar!.holidays.length, publicHolidays.length, reason: p.code);
    }
  });

  testWidgets('страница показывает семестры, преподавателей и подробности', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 28, 8), stored: {'preferences': '{"theme":"light","onboarded":true,"seasonal":false}'});
    await tester.runAsync(c.planData);
    await pumpApp(tester, c);
    tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed('/plan');
    await pumpUntilFound(tester, find.text('3 семестр'));
    expect(find.text('сейчас'), findsOneWidget);
    expect(find.text('2 курс'), findsOneWidget);
    await tester.tap(find.text('3 курс'));
    await tester.pumpAndSettle();
    expect(find.text('5 семестр'), findsOneWidget);
    expect(find.textContaining('сейчас у ПИ-24'), findsWidgets);
    await tester.tap(find.text('Операционные системы'));
    await tester.pumpAndSettle();
    expect(find.text('3 курс, 5 семестр'), findsOneWidget);
    expect(find.text('Экзамен, Курсовой проект'), findsOneWidget);
    await unmount(tester);
  });
}
