import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_lab/data/backup.dart';
import 'package:flutter_lab/domain/badges.dart';
import 'package:flutter_lab/domain/compare.dart';
import 'package:flutter_lab/domain/deadline.dart';
import 'package:flutter_lab/domain/evening.dart';
import 'package:flutter_lab/domain/exam_topics.dart';
import 'package:flutter_lab/domain/planned.dart';
import 'package:flutter_lab/domain/schedule.dart';
import 'package:flutter_lab/domain/schedule_share.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_lab/data/session_items.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';

void main() {
  setUpAll(loadFonts);

  final exam = DateTime.utc(2027, 1, 14);

  group('сессия', () {
    test('в книге есть все группы, даты внутри сессии и нет воскресений', () {
      final book = readSeed().sessionBook;
      final codes = {for (final p in loadSeedPackages()) p.code};
      expect(book.groups.keys.toSet(), codes);
      for (final events in book.groups.values) {
        for (final e in events.where((e) => e.kind != 'credit')) {
          expect(e.date.compareTo('2027-01-11') >= 0 && e.date.compareTo('2027-01-30') <= 0, isTrue, reason: e.date);
          expect(isoDay(parseYmd(e.date)!), isNot(7));
          expect(toMinutes(e.end), greaterThan(toMinutes(e.start)));
        }
      }
    });

    test('зачёты есть у всех групп, стоят в зачётной неделе и не накладываются', () {
      final book = readSeed().sessionBook;
      expect(book.groups.values.expand((e) => e).where((e) => e.kind == 'credit'), hasLength(242));
      for (final group in book.groups.entries) {
        final credits = group.value.where((e) => e.kind == 'credit').toList();
        expect(credits, isNotEmpty, reason: group.key);
        for (final e in credits) {
          expect(e.date.compareTo('2026-12-24') >= 0 && e.date.compareTo('2026-12-30') <= 0, isTrue, reason: '${group.key} ${e.date}');
          expect(isoDay(parseYmd(e.date)!), isNot(7));
          expect(toMinutes(e.end) - toMinutes(e.start), 120, reason: group.key);
          expect(e.rooms, isNotEmpty);
          expect(e.teachers, isNotEmpty);
        }
        expect({for (final e in credits) '${e.date} ${e.start}'}, hasLength(credits.length), reason: group.key);
      }
    });

    test('у ПИ-25а пять зачётов и пять экзаменов, экзамен виден в расписании дня', () async {
      final c = await makeController(group: 'ПИ-25а', subgroup: 1);
      final items = sessionItems(c.model.value!);
      expect(items.where((x) => x.lesson.lesson.kind == 'credit'), hasLength(5));
      expect(items.where((x) => x.lesson.lesson.kind == 'exam'), hasLength(5));
      final day = c.model.value!.items(exam);
      expect(day.single.lesson.kind, 'exam');
      expect(day.single.lesson.subject, 'Человеко-машинное взаимодействие');
      expect(c.model.value!.findLesson(exam, day.single.key), isNotNull);
    });

    test('после сессии осеннее расписание не повторяется', () async {
      final c = await makeController(group: 'ПИ-25а', subgroup: 1);
      final day = DateTime.utc(2027, 2, 8);
      expect(c.model.value!.items(day), isEmpty);
      expect(dayOff(c.model.value!.pkg, day), 'Расписание ещё не вышло');
    });

    test('экзаменатор видит экзамены своих групп', () async {
      final c = await makeController(group: 'ПИ-25а', subgroup: 1);
      final model = c.teacherModelOf('Рычка О.В.', const []);
      expect(model.items(exam).map((x) => x.lesson.kind), contains('exam'));
    });
  });

  group('свои занятия', () {
    test('повторяются через неделю и попадают в расписание группы', () async {
      final c = await makeController(group: 'ПИ-25а', subgroup: 1);
      c.store.saveOwn(const PlannedEvent(id: '1', date: '2026-10-24', start: '18:00', end: '19:30', kind: 'other', subject: 'Волейбол', repeat: Repeat.biweekly));
      bool has(int day, int month) => c.model.value!.items(DateTime.utc(2026, month, day)).any((x) => x.lesson.subject == 'Волейбол');
      expect(has(24, 10), isTrue);
      expect(has(31, 10), isFalse);
      expect(has(7, 11), isTrue);
      expect(has(17, 10), isFalse);
      c.store.removeOwn('1');
      expect(has(24, 10), isFalse);
    });

    test('чужая группа своих занятий не показывает', () async {
      final c = await makeController(group: 'ПИ-25а', subgroup: 1);
      c.store.saveOwn(const PlannedEvent(id: '1', date: '2026-10-24', start: '18:00', end: '19:30', kind: 'other', subject: 'Волейбол'));
      final other = loadSeedPackages().firstWhere((p) => p.code == 'ПИ-25б');
      expect(c.modelOf(other).items(DateTime.utc(2026, 10, 24)).any((x) => x.lesson.subject == 'Волейбол'), isFalse);
    });
  });

  test('темы: список вставляется строками, повторы не добавляются, план кончается до экзамена', () {
    final topics = addTopics(const [], 'А', '1. Множества\n2) Графы\n\n- Деревья', 't');
    expect(topics.map((t) => t.title), ['Множества', 'Графы', 'Деревья']);
    expect(addTopics(topics, 'А', 'Графы', 'x'), hasLength(3));
    final half = [topics.first.toggled(), ...topics.skip(1)];
    expect(readiness(half), 33);
    final plan = studyPlan(half, DateTime.utc(2027, 1, 10), exam);
    expect([for (final d in plan) ...d.topics.map((t) => t.title)], ['Графы', 'Деревья']);
    expect(plan.every((d) => d.date.isBefore(exam)), isTrue);
  });

  test('достижения и серия дней', () {
    var visits = const Visits();
    for (var i = 0; i < 7; i++) {
      visits = visits.on(DateTime.utc(2026, 12, 1 + i));
    }
    expect(visits.streak, 7);
    expect(identical(visits.on(DateTime.utc(2026, 12, 7)), visits), isTrue);
    final broken = visits.on(DateTime.utc(2026, 12, 20));
    expect((broken.streak, broken.best), (1, 7));
    expect(badgesFor(const BadgeFacts()).where((b) => b.earned), isEmpty);
    expect(badgesFor(const BadgeFacts(bestStreak: 7)).where((b) => b.earned), isNotEmpty);
  });

  test('календарь: CRLF, строки до 75 байт, московское время в UTC, без повторов идентификаторов', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final days = shareDays(c.model.value!.items, DateTime.utc(2027, 1, 11), DateTime.utc(2027, 1, 30));
    final text = icsCalendar(name: 'ПИ-25а', days: days, names: c.names, now: DateTime.utc(2026, 12, 24));
    expect(text.startsWith('BEGIN:VCALENDAR\r\n'), isTrue);
    expect(text.replaceAll('\r\n', '').contains('\n'), isFalse);
    for (final line in text.split('\r\n')) {
      expect(utf8.encode(line).length, lessThanOrEqualTo(75));
    }
    expect('BEGIN:VEVENT'.allMatches(text).length, shareCount(days));
    expect(text, contains('DTSTART:20270114T090000Z'));
    final ids = RegExp(r'UID:(\S+)').allMatches(text.replaceAll('\r\n ', '')).map((m) => m[1]).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('вечернее напоминание: только перед учебным днём и не в прошлом', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final now = DateTime.utc(2026, 10, 23, 18);
    final notes = eveningNotes(items: c.model.value!.items, today: DateTime.utc(2026, 10, 23), nowMillis: now.millisecondsSinceEpoch);
    expect(notes, isNotEmpty);
    for (final n in notes) {
      expect(n.at, greaterThan(now.millisecondsSinceEpoch));
      final local = toMsk(DateTime.fromMillisecondsSinceEpoch(n.at, isUtc: true));
      expect(local.hour, 20);
      expect(c.model.value!.items(addDays(DateTime.utc(local.year, local.month, local.day), 1)), isNotEmpty);
    }
    expect({for (final n in notes) n.id}, hasLength(notes.length));
  });

  test('сравнение: общие окна не пересекаются с парами', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final other = c.modelOf(loadSeedPackages().firstWhere((p) => p.code == 'ИИ-25а'));
    final day = DateTime.utc(2026, 10, 22);
    final a = c.model.value!.items(day), b = other.items(day);
    final result = compareDay(day, a, b, bellsForDay(defaultBells, isoDay(day)));
    for (final free in result.free) {
      for (final busy in [...busySpans(a), ...busySpans(b)]) {
        expect(free.to <= busy.from || free.from >= busy.to, isTrue);
      }
    }
  });

  test('копия данных: сохраняется, восстанавливается и не принимает чужой файл', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    c.store.saveDeadline(const Deadline(id: 'd', title: 'Сдать', due: '2026-12-30', createdAt: ''));
    c.store.setTopics(addTopics(const [], 'А', 'Графы', 't'));
    final text = backupText(c.store.exportAll());
    final target = await makeController();
    await target.restoreBackup(parseBackup(text)!);
    expect(target.store.deadlines.value.single.title, 'Сдать');
    expect(target.store.topics.value.single.title, 'Графы');
    expect(target.model.value?.pkg.code, 'ПИ-25а');
    expect(parseBackup('{}'), isNull);
    expect(parseBackup('не файл'), isNull);
    expect(parseBackup('{"app":"donntu","data":{"notes":5}}'), isNull);
    await target.restoreBackup(parseBackup('{"app":"donntu","data":{"notes":"{}","deadlines":"5","own":"[1]"}}')!);
    expect(target.store.deadlines.value, isEmpty);
  });

  testWidgets('страницы: сессия ведёт к подготовке, темы отмечаются', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 24, 7));
    c.store.setTopics(addTopics(const [], 'Дискретная математика', 'Графы\nМножества', 't'));
    await pumpApp(tester, c);
    await go(tester, '/session');
    expect(find.text('ЗАЧЁТЫ'), findsOneWidget);
    await go(tester, '/exam?subject=${Uri.encodeQueryComponent('Дискретная математика')}');
    expect(find.text('0 %'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Не смотрел: Графы'));
    await tester.pumpAndSettle();
    expect(find.text('50 %'), findsOneWidget);
    expect(c.store.topics.value.first.done, isTrue);
    await unmount(tester);
  });

  testWidgets('поиск находит сервис и предмет сразу', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/search');
    await tester.enterText(find.byType(TextField), 'дискрет');
    await pumpUntilFound(tester, find.text('Дискретная математика'));
    expect(find.text('ПРЕДМЕТЫ'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'пропуск');
    await pumpUntilFound(tester, find.text('Мои пропуски'));
    expect(find.text('СЕРВИСЫ'), findsOneWidget);
    await unmount(tester);
  });
}
