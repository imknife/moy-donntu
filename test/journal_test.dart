import 'dart:convert';

import 'package:flutter_lab/domain/journal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final students = [for (final (i, n) in ['Абрамов Пётр Ильич', 'Белова Анна', 'Волков Р. С.'].indexed) Student(id: 's$i', name: n)];
  const start = ClassLog(subject: 'Базы данных', group: 'ПИ-25а', labs: 3);

  test('список группы разбирается из заметки, таблицы и ведомости', () {
    expect(parseRoster('1. Абрамов Пётр Ильич\n2) Белова Анна\n\n 3  Волков Р. С.'), ['Абрамов Пётр Ильич', 'Белова Анна', 'Волков Р. С.']);
    expect(parseRoster('\uFEFF№;ФИО;Группа\r\n1;Абрамов Пётр Ильич;ПИ-25а\r\n2;Белова Анна;ПИ-25а'), ['Абрамов Пётр Ильич', 'Белова Анна']);
    expect(parseRoster('1\tАбрамов\tПётр\tИльич\n2\tБелова\tАнна'), ['Абрамов Пётр Ильич', 'Белова Анна']);
    expect(parseRoster('Белова Анна\nБелова Анна\nСалтыков-Щедрин Иван'), ['Белова Анна', 'Салтыков-Щедрин Иван']);
    expect(parseRoster('   \n\n'), isEmpty);
  });

  test('повторный ввод списка сохраняет отметки прежних студентов', () {
    var n = 0;
    final merged = mergeRoster(students, ['Волков Р. С.', 'абрамов петр ильич', 'Яковлев Лев'], () => 'n${n++}');
    expect(merged.map((s) => s.id), ['s0', 's2', 'n0']);
    final journal = const Journal().withRoster('ПИ-25а', students).withClass(start.withLab(['s0', 's1'], 1, labAccepted).withFinal(['s1'], finalCredit).withVisit('2026-11-10#2', 's1', visitAbsent));
    final next = journal.withRoster('ПИ-25а', merged);
    final log = next.of('Базы данных', 'ПИ-25а');
    expect(log.labsDone('s0'), 1);
    expect(log.labMarks.containsKey('s1'), isFalse);
    expect(log.finals, isEmpty);
    expect(log.visits['2026-11-10#2'], isEmpty);
  });

  test('лабораторные: принятие, доработка, долги и допуск', () {
    var log = start.withLab(['s0', 's1'], 1, labAccepted).withLab(['s0'], 2, '4').withLab(['s0'], 3, labRework);
    expect(log.labsDone('s0'), 2);
    expect(log.debts('s0'), [3]);
    expect(log.admitted('s0'), isFalse);
    log = log.withLab(['s0'], 3, '5');
    expect(log.admitted('s0'), isTrue);
    expect(log.withAdmit('s1', true).admitted('s1'), isTrue);
    expect(log.withAdmit('s0', false).admitted('s0'), isFalse);
    expect(log.withLab(['s0'], 3, null).debts('s0'), [3]);
    expect(log.doneBy(1, students), 2);
  });

  test('посещаемость и сводка', () {
    final log = start.withCheck('2026-11-10#2').withVisit('2026-11-10#2', 's0', visitAbsent).withVisit('2026-11-17#2', 's0', visitLate).withVisit('2026-11-17#2', 's1', visitExcused).withFinal(['s0', 's1'], finalCredit).withFinal(['s2'], finalFail);
    expect(log.missed('s0'), 1);
    expect(log.missed('s1'), 0);
    final stats = classStats(log, students);
    expect(stats.visitPercent, 67);
    expect(stats.finals, 3);
    expect(stats.passed, 2);
    expect(classStats(const ClassLog(), const []).labPercent, 0);
    expect(log.withoutCheck('2026-11-17#2').visits.length, 1);
  });

  test('журнал переживает сохранение, предмет с «КП» не создаёт второй', () {
    final journal = const Journal().withRoster('ПИ-25а', students).withClass(start.withLab(['s0'], 1, '5').withNote('s0', ' спросить про индексы ').copyWith(exam: true));
    final back = Journal.fromJson(jsonDecode(jsonEncode(journal.toJson())) as Map<String, dynamic>);
    expect(back.roster('ПИ-25а').map((s) => s.name), students.map((s) => s.name));
    expect(back.of('КП "Базы данных"', 'ПИ-25а').lab('s0', 1), '5');
    expect(back.of('Базы данных', 'ПИ-25а').notes['s0'], 'спросить про индексы');
    expect(back.of('Базы данных', 'ПИ-25а').exam, isTrue);
    expect(back.of('Базы данных', 'ПИ-25б').blank, isTrue);
  });

  test('выгрузка: таблица, должники и ведомость', () {
    final log = start.withLab(['s0', 's1'], 1, labAccepted).withLab(['s0'], 2, '4').withLab(['s0'], 3, '5').withVisit('2026-11-10#2', 's1', visitAbsent).withFinal(['s0'], finalCredit).withNote('s2', 'взял; "вариант 5"');
    final csv = journalCsv(log, students);
    expect(csv.startsWith('\uFEFF№;Студент;Подгруппа;Лаб 1;Лаб 2;Лаб 3;Сдано;10.11;Пропусков;Допуск;Итог;Заметка\r\n'), isTrue);
    expect(csv, contains('1;Абрамов Пётр Ильич;;+;4;5;3;;0;да;зачтено;'));
    expect(csv, contains('2;Белова Анна;;+;;;1;н;1;нет;;'));
    expect(csv, contains('"взял; ""вариант 5"""'));
    expect(debtorsText(log, students), 'Базы данных, ПИ-25а\nНе сдано:\nБелова А.: лабораторные 2, 3\nВолков Р. С.: лабораторные 1, 2, 3');
    expect(finalsText(log, students, exam: false), contains('1. Абрамов Пётр Ильич: зачтено'));
    expect(finalsText(log, students, exam: false), contains('2. Белова Анна: нет допуска'));
  });
}
