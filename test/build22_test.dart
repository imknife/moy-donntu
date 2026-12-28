import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart' show TextField;
import 'package:flutter_lab/data/session_items.dart';
import 'package:flutter_lab/domain/directory.dart';
import 'package:flutter_lab/domain/evening.dart';
import 'package:flutter_lab/domain/exam_kit.dart';
import 'package:flutter_lab/domain/exam_topics.dart';
import 'package:flutter_lab/domain/planned.dart';
import 'package:flutter_lab/domain/session_result.dart';
import 'package:flutter_lab/domain/semester_recap.dart';
import 'package:flutter_lab/domain/study_log.dart';
import 'package:flutter_lab/domain/ticket_import.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_lab/ui/routes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';
import 'widget_sync_test.dart' show RecordingBridge;

const subject = 'Дискретная математика';

String topicsJson([int count = 4]) => jsonEncode([for (var i = 0; i < count; i++) {'id': 't$i', 'subject': subject, 'title': 'Тема $i', 'answer': 'Ответ $i'}]);

void main() {
  setUpAll(loadFonts);

  test('билеты из текста: ответы под номером, вложенные номера не режут билет', () {
    final list = parseTickets('Вопросы\n1. Множества\nОтвет: совокупность\n1) первый признак\n5) пятый\n2. Графы\n3. Деревья\nбез циклов');
    expect([for (final t in list) t.title], ['Множества', 'Графы', 'Деревья']);
    expect(list.first.answer, 'совокупность\n1) первый признак\n5) пятый');
    expect(list.last.answer, 'без циклов');
    expect(parseTickets('Множества\n- Графы').map((t) => t.title), ['Множества', 'Графы']);
    expect(parseTickets(''), isEmpty);
  });

  test('билеты с ответами: отправленный текст читается обратно без потерь', () {
    const topics = [
      ExamTopic(id: '1', subject: subject, title: 'Множества', answer: '1. определение\n2. операции'),
      ExamTopic(id: '2', subject: subject, title: 'Графы'),
    ];
    final back = parseTickets(topicsText(subject, topics));
    expect([for (final t in back) (t.title, t.answer)], [('Множества', '1. определение\n2. операции'), ('Графы', '')]);
    final merged = addDrafts(const [ExamTopic(id: 'x', subject: subject, title: 'множества')], subject, back, 'n');
    expect(merged, hasLength(2));
    expect(merged.first.answer, startsWith('1. определение'));
  });

  test('билеты из Word: нумерация списка, подпункты и текст ответа', () {
    final text = ticketFileText('b.docx', File('test/fixtures/tickets.docx').readAsBytesSync());
    final list = parseTickets(text);
    expect([for (final t in list) t.title], ['Множества & операции', 'Графы', 'Деревья']);
    expect(list.first.answer, 'Объединение и пересечение\nпустое множество');
    expect(() => ticketFileText('b.pdf', Uint8List(4)), throwsA(isA<TicketFileError>()));
    expect(() => ticketFileText('b.docx', Uint8List.fromList([0x50, 0x4B, 3, 4, 0, 0])), throwsA(isA<TicketFileError>()));
    expect(ticketFileText('a.txt', Uint8List.fromList([0xC3, 0xF0, 0xE0, 0xF4, 0xFB])), 'Графы');
  });

  test('таймер: время пишется один раз и по дню начала', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final start = DateTime.utc(2027, 1, 12, 20, 50).millisecondsSinceEpoch;
    c.store.startFocus(FocusRun(subject: subject, start: start, end: start + focusMinutes * 60000));
    expect(c.store.stopFocus(start + 90 * 60000), focusMinutes);
    expect(c.store.stopFocus(start + 90 * 60000), 0);
    expect(c.store.study.value.single.date, '2027-01-12');
    c.store.startFocus(FocusRun(subject: subject, start: start, end: start + 300000, rest: true));
    expect(c.store.stopFocus(start + 300000), 0);
    expect(studiedFor(c.store.study.value, subject), focusMinutes);
  });

  test('напоминания об экзамене: за 7, 3 и 1 день, не больше одного за вечер', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final today = DateTime.utc(2027, 1, 2);
    final session = upcomingSession(c.model.value!, today, 0);
    final topics = [for (final x in session) ExamTopic(id: x.lesson.key, subject: x.lesson.lesson.subject, title: 'А')];
    final notes = examNotes(session: session, nowMillis: today.millisecondsSinceEpoch, topics: topics);
    expect(notes.map((n) => n.at).toSet(), hasLength(notes.length));
    expect(notes.map((n) => n.id).toSet(), hasLength(notes.length));
    expect(notes.any((n) => n.title == 'Экзамен через 7 дней'), isTrue);
    expect(notes.any((n) => n.title == 'Экзамен через 3 дня' && n.body.contains('Осталось 2 билета')), isTrue);
    expect(notes.every((n) => canLaunch(n.page)), isTrue);
    expect(notes.every((n) => toMsk(DateTime.fromMillisecondsSinceEpoch(n.at, isUtc: true)).hour == 20), isTrue);
  });

  test('билет дня: каждое утро по ближайшему экзамену, в день экзамена молчит', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final today = DateTime.utc(2027, 1, 11);
    final session = upcomingSession(c.model.value!, today, 0);
    final graded = session.where((x) => x.lesson.lesson.kind == 'exam').first;
    final topics = [for (var i = 0; i < 3; i++) ExamTopic(id: '$i', subject: graded.lesson.lesson.subject, title: 'Б$i')];
    final notes = ticketNotes(session: session, topics: topics, today: DateTime.utc(2027, 1, 4), nowMillis: DateTime.utc(2027, 1, 4).millisecondsSinceEpoch);
    expect(notes, isNotEmpty);
    expect(notes.map((n) => n.body).toSet().length, greaterThan(1));
    expect(notes.every((n) => canLaunch(n.page) && n.page.startsWith('ticket?')), isTrue);
    final examMorning = graded.date.add(const Duration(hours: 6)).millisecondsSinceEpoch;
    expect(notes.any((n) => n.at == examMorning), isFalse);
  });

  test('план начинается после предыдущего экзамена', () {
    final today = DateTime.utc(2027, 1, 5), exam = DateTime.utc(2027, 1, 20);
    expect(planStart(today, exam, [DateTime.utc(2027, 1, 14)]), DateTime.utc(2027, 1, 15));
    expect(planStart(today, exam, [DateTime.utc(2027, 1, 19)]), DateTime.utc(2027, 1, 19));
    expect(planStart(today, exam, const []), today);
  });

  test('состояния билета и список вещей', () {
    const topic = ExamTopic(id: '1', subject: subject, title: 'А');
    final day = DateTime.utc(2027, 1, 5);
    expect(topic.state, TicketState.fresh);
    expect(topic.rated(false, day).state, TicketState.hard);
    expect(topic.rated(true, day).state, TicketState.known);
    final kit = const ExamKit().toggled('Ручка', '2027-01-12').withItem(' Вода ');
    expect(kit.takenOn('2027-01-12'), {'Ручка'});
    expect(kit.takenOn('2027-01-14'), isEmpty);
    expect(ExamKit.fromJson(kit.toJson()).items.last, 'Вода');
  });

  test('пересдача: старая двойка не закрывает новую дату', () {
    const old = ExamResult(subject: subject, kind: 'exam', mark: 2, date: '2027-01-12');
    expect(old.covers('2027-01-12'), isTrue);
    expect(old.covers('2027-02-01'), isFalse);
    expect(const ExamResult(subject: subject, kind: 'exam', mark: 4, date: '2027-01-12').covers('2027-02-01'), isTrue);
    expect(ExamResult.fromJson(old.toJson()).date, old.date);
  });

  test('аудитории из сессии попадают в справочник, корпус 6 есть', () {
    final book = readSeed().sessionBook;
    final packages = [for (final p in loadSeedPackages()) book.apply(p)];
    final list = roomList(packages).free;
    expect(list.where((r) => r.building == 6), isNotEmpty);
    final known = {for (final r in list) shortKey(r.label)};
    for (final events in book.groups.values) {
      for (final e in events) {
        for (final r in e.rooms) {
          if (roomFromLabel(r).building != null) expect(known, contains(shortKey(r)));
        }
      }
    }
  });

  test('итоги семестра считают прошедшие пары', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final model = c.model.value!;
    final recap = semesterRecap(items: model.items, semesterStart: model.pkg.semesterStart, today: DateTime.utc(2026, 12, 27), minute: 600);
    expect(recap.pairs, greaterThan(100));
    expect(recap.busiestPairs, inInclusiveRange(3, 7));
    expect(recap.minutes, greaterThan(recap.pairs * 80));
  });

  testWidgets('подготовка: файл Word, ответ по нажатию, галочка как «Знаю»', (tester) async {
    final files = FakeFiles()..content = (name: 'билеты.docx', bytes: File('test/fixtures/tickets.docx').readAsBytesSync());
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 5, 7), files: files);
    await pumpApp(tester, c);
    await go(tester, '/exam?subject=${Uri.encodeQueryComponent(subject)}');
    await tester.tap(find.text('Добавить билеты'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Файл Word или txt'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('найдено 3 билета, с ответами 1', caseSensitive: false)), findsOneWidget);
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(c.store.topics.value, hasLength(3));
    await tester.ensureVisible(find.text('Графы').first);
    await tester.tap(find.text('Графы').first);
    await tester.pumpAndSettle();
    expect(find.text('Ответ ещё не записан'), findsOneWidget);
    expect(c.store.topics.value.any((t) => t.done), isFalse);
    await tester.tap(find.bySemanticsLabel('Не смотрел: Графы'));
    await tester.pumpAndSettle();
    expect(c.store.topics.value[1].due, isNotNull);
    await unmount(tester);
  });

  testWidgets('пробный экзамен: два вопроса сразу, итог без оценки', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 5, 7), stored: {'exam-topics': topicsJson()});
    await pumpApp(tester, c);
    await go(tester, '/mock?subject=${Uri.encodeQueryComponent(subject)}');
    expect(find.text('Вопрос 2'), findsOneWidget);
    await tester.tap(find.text('Проверить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Знаю').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Не знаю').last);
    await tester.tap(find.text('Не знаю').last);
    await tester.pumpAndSettle();
    expect(find.text('1 из 2'), findsOneWidget);
    expect(c.store.topics.value.where((t) => t.state == TicketState.hard), hasLength(1));
    await unmount(tester);
  });

  testWidgets('день экзамена: карточка, вещи и будильник накануне', (tester) async {
    final probe = await makeController(group: 'ПИ-25а', subgroup: 1);
    final exam = upcomingSession(probe.model.value!, DateTime.utc(2027, 1, 11), 0).firstWhere((x) => x.lesson.lesson.kind == 'exam');
    final bridge = RecordingBridge();
    final eve = addDays(exam.date, -1).add(const Duration(hours: 17));
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: eve, native: bridge);
    c.tab.value = 0;
    c.store.setPrefs((p) => p.copyWith(startScreen: 'overview', onboarded: true));
    await pumpApp(tester, c);
    await tester.pumpAndSettle();
    expect(find.text('Завтра'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Будильник на ')));
    await tester.pumpAndSettle();
    expect(bridge.alarms.single.$1, exam.lesson.bell.startMinutes - 120);
    await tester.tap(find.text('Взять с собой'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ручка'));
    await tester.pumpAndSettle();
    expect(find.text('1 из 3'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('итог экзамена: двойка открывает дату пересдачи, вопросы сохраняются', (tester) async {
    final probe = await makeController(group: 'ПИ-25а', subgroup: 1);
    final exam = upcomingSession(probe.model.value!, DateTime.utc(2027, 1, 11), 0).firstWhere((x) => x.lesson.lesson.kind == 'exam');
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: exam.date.add(const Duration(hours: 18)));
    await pumpApp(tester, c);
    await go(tester, '/results');
    await tester.tap(find.text(exam.lesson.lesson.subject).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.text('Дата пересдачи'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Теорема Эйлера');
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(c.store.asked.value.single.text, 'Теорема Эйлера');
    expect(c.store.results.value.single.failed, isTrue);
    await unmount(tester);
  });

  testWidgets('таймер, «Поделиться» и итоги открываются', (tester) async {
    final bridge = RecordingBridge()..shared = (text: '1. Графы\n2. Деревья', name: '', bytes: null);
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 5, 7), native: bridge, stored: {'exam-topics': topicsJson(1)});
    await pumpApp(tester, c);
    await go(tester, '/focus?subject=${Uri.encodeQueryComponent(subject)}');
    await tester.tap(find.text('Начать'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.store.focus.value?.subject, subject);
    expect(bridge.notes.keys, contains(focusId));
    await tester.tap(find.text('Закончить'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.store.focus.value, isNull);
    await go(tester, '/import');
    await tester.tap(find.text(subject).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(c.store.topics.value, hasLength(3));
    await go(tester, '/recap');
    expect(find.text('За семестр'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('билет дня открывается по номеру и засчитывается', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 5, 7), stored: {'exam-topics': topicsJson()});
    await pumpApp(tester, c);
    await go(tester, '/ticket?subject=${Uri.encodeQueryComponent(subject)}&id=t2');
    expect(find.text('Тема 2'), findsOneWidget);
    await tester.tap(find.text('Знаю'));
    await tester.pumpAndSettle();
    expect(c.store.topics.value[2].state, TicketState.known);
    await unmount(tester);
  });
}
