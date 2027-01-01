import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' show TextField;
import 'package:flutter_lab/data/ace_client.dart';
import 'package:flutter_lab/data/records.dart';
import 'package:flutter_lab/data/secret_store.dart';
import 'package:flutter_lab/data/session_items.dart';
import 'package:flutter_lab/domain/ace.dart';
import 'package:flutter_lab/domain/attendance.dart';
import 'package:flutter_lab/domain/evening.dart';
import 'package:flutter_lab/domain/notices.dart';
import 'package:flutter_lab/domain/official.dart';
import 'package:flutter_lab/domain/session_result.dart';
import 'package:flutter_lab/domain/ticket_import.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';
import 'widget_sync_test.dart' show RecordingBridge;

Map<String, dynamic> row(String dis, String form, String mark, int? number, {int sem = 3, String? date}) =>
    {'dis': dis, 'controlForm': form, 'mark': mark, 'markNumber': number, 'sem': sem, 'course': 2, 'dateExam': date};

ZachBook bookOf(List<Map<String, dynamic>> rows) => ZachBook.fromJson({'studentName': 'Студент', 'currentSem': 3, 'loadedAt': 1, 'share': [], 'rows': rows});

ZachRow rowOf(String mark, int? number) => bookOf([row('Физика', 'Экзамен', mark, number)]).rows.single;

void main() {
  setUpAll(loadFonts);

  test('оценка из зачётки: зачёт, экзамен, незачёт и пустая строка', () {
    expect(officialMark(rowOf('Зачтено', 7), 'credit'), 1);
    expect(officialMark(rowOf('Не зачтено', null), 'credit'), 0);
    expect(officialMark(rowOf('Отл', 5), 'exam'), 5);
    expect(officialMark(rowOf('Неуд', 2), 'exam'), 2);
    expect(officialMark(rowOf('Не явился', null), 'exam'), 2);
    expect(officialMark(rowOf('', null), 'exam'), isNull);
  });

  test('оценка из зачётки: только текущий семестр, нужная форма и один предмет', () {
    final book = bookOf([
      row('Физика', 'Экзамен', 'Хор', 4, sem: 2),
      row('Физика', 'Зачет', 'Зачет', 7, date: '25.12.2026'),
      row('Иностранный язык (английский)', 'Зачет', 'Зачет', 7),
      row('Иностранный язык (немецкий)', 'Зачет', '', null),
    ]);
    expect(officialResult(book, 'Физика', 'exam'), isNull);
    final credit = officialResult(book, 'физика', 'credit')!;
    expect((credit.mark, credit.date, credit.official), (1, '2026-12-25', true));
    expect(officialResult(book, 'Иностранный язык', 'credit'), isNull);
    expect(currentMarks(book), hasLength(2));
  });

  test('лента кабинета: оценка разбирается на предмет, слово и дату', () {
    AceFeedItem item(String text) => AceFeedItem(id: '1', category: 'Зачетная книжка', kind: 'grade', text: text, date: null, time: null, isNew: true);
    expect(gradeNews(item('Вам 25.12.2026 выставлена оценка «Зачтено» за зачет по дисциплине «Физика» за 2 курс 3 семестр')), (subject: 'Физика', word: 'Зачтено', date: '2026-12-25'));
    expect(gradeNews(item('Зачётная книжка обновлена')), isNull);
    final notices = buildNotices(changes: const [], deadlines: const [], today: DateTime.utc(2026, 12, 26), minute: 600, grades: const [(id: '7', subject: 'Физика', word: 'Зачтено', date: '2026-12-25')]);
    expect((notices.single.title, notices.single.route), ('Физика', 'gradebook'));
    expect(notices.single.text, startsWith('Зачтено · '));
  });

  test('журнал: часы одной пары складываются, опоздание не считается пропуском', () {
    final items = groupPasses([
      for (final hour in [1, 2]) {'dis': 'Физика, п/г 2', 'type': 'Лек ', 'date': '07.09.2026', 'hour': hour, 'value': 'Н  '},
      {'dis': 'Физика', 'type': 'Лаб', 'date': '08.09.2026', 'hour': 1, 'value': 'О'},
      {'dis': 'Химия', 'type': 'Лек', 'date': '09.09.2026', 'hour': 1, 'value': 'У'},
      {'dis': 'Химия', 'type': 'Лек', 'date': '10.09.2026', 'hour': 1, 'value': '  '},
    ]);
    expect([for (final p in items) (p.subject, p.date, p.hours, p.label)], [
      ('Химия', '2026-09-09', 1, 'Уважительная'),
      ('Физика', '2026-09-08', 1, 'Опоздание'),
      ('Физика', '2026-09-07', 2, 'Пропуск'),
    ]);
    final journal = PassJournal(items: items, percent: 3.5, totalHours: 120);
    expect(journal.hours, 3);
    expect(PassJournal.fromJson(jsonDecode(jsonEncode(journal.toJson())) as Map<String, dynamic>).hours, 3);
  });

  testWidgets('кабинет: зачёт из зачётки и пропуски журнала доходят до экранов, фоновая проверка включается и выключается', (tester) async {
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    final probe = await makeController(group: 'ПИ-25а', subgroup: 1);
    final credit = sessionItems(probe.model.value!).firstWhere((x) => x.lesson.lesson.kind == 'credit');
    final subject = credit.lesson.lesson.subject;
    final day = [
      for (var i = 0; i < 60; i++)
        for (final it in probe.model.value!.items(addDays(DateTime.utc(2026, 9, 7), i)))
          if (it.lesson.kind == 'lecture') (date: addDays(DateTime.utc(2026, 9, 7), i), lesson: it),
    ].first;
    final date = ymd(day.date).split('-').reversed.join('.');
    final server = (await tester.runAsync(() => HttpServer.bind(InternetAddress.loopbackIPv4, 0)))!;
    addTearDown(() => server.close(force: true));
    final asked = <String>{};
    server.listen((request) async {
      final path = request.uri.path.replaceFirst('/api/', '');
      asked.add('${request.method} $path');
      final data = switch (path) {
        'tokenauth' => {'user': {'studentID': 5, 'userID': -5}},
        'EducationalActivity/ZachBook' => {
            'studentName': 'Студент',
            'currentSem': 3,
            'zachBook': [{'dis': subject, 'controlForm': 'Зачет', 'mark': 'Зачет', 'markNumber': 7, 'sem': 3, 'course': 2, 'date': '25.12.2026'}],
          },
        'Journal/JournalStudentPasses' => {
            'passes': [for (final hour in [1, 2]) {'dis': day.lesson.lesson.subject, 'type': 'Лек ', 'date': date, 'hour': hour, 'value': 'Н  '}],
          },
        'Journals/Stat/Attendance' => {'stat': [{'percent': 98, 'totalHours': 100, 'withReason': 1, 'withoutReason': 1}]},
        'Feed' => {'feed': <Object>[]},
        _ => null,
      };
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'state': data == null ? 0 : 1, 'msg': '', 'data': data}));
      await request.response.close();
    });
    final secrets = MemorySecretStore();
    final records = MemoryRecords();
    await secrets.write('ds:ace:token', 'tok');
    await secrets.write('donntu-server-session', 'local:abc');
    final bridge = RecordingBridge();
    final c = await makeController(
      group: 'ПИ-25а',
      subgroup: 1,
      now: DateTime.utc(2026, 12, 28, 9),
      secrets: secrets,
      records: records,
      native: bridge,
      ace: AceClient(baseUrl: 'http://127.0.0.1:${server.port}', secrets: secrets, records: records),
    );
    await c.auth.restore();
    unawaited(c.syncCabinet(force: true));
    for (var i = 0; i < 60 && (bridge.watched.isEmpty || c.auth.passes.value.data == null); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(asked.every((x) => x.startsWith('GET')), isTrue);
    final result = c.store.results.value.single;
    expect((result.subject, result.mark, result.official), (subject, 1, true));
    final watch = jsonDecode(bridge.watched.last) as Map<String, dynamic>;
    expect(watch['url'], endsWith('/api/EducationalActivity/ZachBook?studentID=5'));
    expect(watch['marks'], hasLength(1));

    await pumpApp(tester, c);
    await go(tester, '/attendance');
    expect(find.textContaining('2 ЧАСА, БЕЗ ПРИЧИНЫ 1'), findsOneWidget);
    await tester.tap(find.text('Перенести в мои пропуски'));
    await tester.pumpAndSettle();
    expect(c.store.marks.value.single.visit, Visit.absent);
    expect(find.text('Перенести в мои пропуски'), findsNothing);

    c.store.setPrefs((p) => p.copyWith(gradeAlerts: false));
    await tester.pump();
    c.store.setPrefs((p) => p.copyWith(gradeAlerts: true));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    unawaited(c.auth.logout());
    await tester.pumpAndSettle();
    expect(c.store.results.value, isEmpty);
    expect(bridge.watched.last, isEmpty);
    await unmount(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(seconds: 30));
  });

  testWidgets('результат: официальный зачёт не правится, «Что спросили» сохраняется при любом закрытии', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 31, 9));
    final subject = sessionItems(c.model.value!).firstWhere((x) => x.lesson.lesson.kind == 'credit').lesson.lesson.subject;
    await pumpApp(tester, c);
    await tester.pumpAndSettle();
    c.store.setOfficial([ExamResult(subject: subject, kind: 'credit', mark: 1, date: '2026-12-25', official: true)]);
    await go(tester, '/results');
    await tester.tap(find.text(subject).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('в зачётке'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Теорема');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(c.store.asked.value.single.text, 'Теорема');
    await unmount(tester);
  });

  test('билеты из текста: пропуск номера, второй раздел, длинный вопрос и вопросы под билетом', () {
    List<String> titles(String text) => [for (final t in parseTickets(text)) t.title];
    expect(titles('1. А\n2. Б\n4. Г\n5. Д\n6. Е'), ['А', 'Б', 'Г', 'Д', 'Е']);
    expect(titles('Раздел 1\n1. А\n2. Б\nРаздел 2\n1. В\n2. Г'), ['А', 'Б', 'В', 'Г']);
    expect(parseTickets('Раздел 1\n1. А\n2. Б\nРаздел 2\n1. В\n2. Г')[1].answer, isEmpty);
    expect(titles('Билет 1\n1. Первый\n2. Второй\nБилет 2\n1. Третий\nОтвет: да'), ['1. Первый 2. Второй', '1. Третий']);
    final long = parseTickets('1. ${'слово ' * 120}\n2. Б').first;
    expect(long.title.length, lessThanOrEqualTo(500));
    expect(long.title.length + long.answer.length, greaterThan(700));
  });

  test('напоминание о паре завтра остаётся в вечер, когда до экзамена неделя', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 2, 9));
    final notes = examNotes(session: sessionItems(c.model.value!), nowMillis: c.clock.now().millisecondsSinceEpoch);
    expect(notes.where((n) => n.title.startsWith('Завтра')), isNotEmpty);
    expect(notes.where((n) => !n.title.startsWith('Завтра')), isNotEmpty);
  });
}
