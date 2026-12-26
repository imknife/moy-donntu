import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/session_items.dart';
import 'package:flutter_lab/data/store.dart';
import 'package:flutter_lab/data/widget_sync.dart';
import 'package:flutter_lab/domain/attendance.dart';
import 'package:flutter_lab/domain/deadline.dart';
import 'package:flutter_lab/domain/evening.dart';
import 'package:flutter_lab/domain/exam_topics.dart';
import 'package:flutter_lab/domain/saved.dart';
import 'package:flutter_lab/domain/session_result.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_lab/ui/day_feed.dart';
import 'package:flutter_lab/ui/directory_pages.dart' show RoomsPage;
import 'package:flutter_lab/ui/results_page.dart';
import 'package:flutter_lab/ui/saved_list.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';
import 'widget_sync_test.dart' show RecordingBridge;

const discrete = 'Дискретная математика';

void main() {
  setUpAll(loadFonts);

  test('билеты: забытый возвращается через три карточки, известный — по дням', () {
    final today = DateTime.utc(2027, 1, 11);
    var topic = const ExamTopic(id: 'a', subject: 'A', title: 'Графы');
    expect(topic.dueOn(today), isTrue);
    for (final (i, step) in reviewSteps.indexed) {
      topic = topic.rated(true, today);
      expect(topic.due, ymd(addDays(today, step)), reason: '$i');
    }
    expect(topic.rated(true, today).due, ymd(addDays(today, reviewSteps.last)));
    expect(topic.dueOn(today), isFalse);
    final forgot = topic.rated(false, today);
    expect((forgot.done, forgot.level, forgot.dueOn(today)), (false, 0, true));
    expect(afterAnswer(['a', 'b', 'c', 'd', 'e'], false), ['b', 'c', 'd', 'a', 'e']);
    expect(afterAnswer(['a', 'b'], false), ['b', 'a']);
    expect(afterAnswer(['a'], false), ['a']);
    expect(afterAnswer(['a', 'b'], true), ['b']);
    expect(ExamTopic.fromJson(topic.toJson()).due, topic.due);
  });

  test('пропуски: считаются отметки, поправка и лимит, прошлый семестр и отмены не в счёт', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final model = c.model.value!;
    final past = pastLessons(items: model.items, semesterStart: model.pkg.semesterStart, today: DateTime.utc(2026, 10, 23), minute: 0);
    expect(past, isNotEmpty);
    expect(past.every((p) => p.date.isBefore(DateTime.utc(2026, 10, 23)) && countsAttendance(p.lesson)), isTrue);
    final sample = past.take(3).toList();
    c.store.setMarks([
      LessonMark.of(sample[0].date, sample[0].lesson, Visit.absent),
      LessonMark.of(sample[1].date, sample[1].lesson, Visit.present),
      LessonMark.of(sample[2].date, sample[2].lesson, Visit.cancelled),
      const LessonMark(date: '2026-03-01', key: 'x', subject: 'Старый', kind: 'lab'),
    ]);
    MissesSummary read() => missesSummary(past: past, semesterStart: model.pkg.semesterStart, marks: c.store.marks.value, cards: c.store.subjects.value);
    expect((read().total, read().present, read().unmarked), (1, 1, past.length - 3));
    final name = sample[0].lesson.lesson.subject;
    c.store.setSubject(name, (s) => s.copyWith(extraMisses: 2, missLimit: 2));
    final row = read().subjects.firstWhere((s) => s.subject == name);
    expect((row.total, row.left, row.overLimit), (3, -1, true));
    c.store.setMarks([LessonMark.of(sample[0].date, sample[0].lesson, Visit.present)]);
    expect((read().total, read().present), (2, 2));
  });

  test('старые записи о пропусках читаются как «не был»', () async {
    final c = await makeController(
      group: 'ПИ-25а',
      stored: {
        'absences': jsonEncode([
          {'date': '2026-10-01', 'key': '1-0-X', 'subject': 'X', 'kind': 'lab', 'reason': 'sick'}
        ])
      },
    );
    expect(c.store.marks.value.single.visit, Visit.absent);
    expect(c.store.marks.value.single.reason, AbsenceReason.sick);
  });

  test('итог сессии: прогноз не смешивается с настоящими оценками', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final model = c.model.value!;
    final exams = [for (final x in sessionItems(model)) if (x.lesson.lesson.kind == 'exam') x];
    final first = exams.first, last = exams.last;
    final results = [ExamResult(subject: first.lesson.lesson.subject, kind: 'exam', mark: 5)];
    final totals = SessionTotals(resultRows(model, results, first.date, guesses: {'exam|${last.lesson.lesson.subject}': 4}));
    expect(totals.actual, 5);
    expect(totals.forecast, 4.5);
    expect(totals.guessing, isTrue);
    expect(averageLabel(4.5), contains(','));
    expect(SessionTotals(resultRows(model, const [], DateTime.utc(2026, 12, 1))).actual, isNull);
  });

  test('сохранённые: порядок перетаскивания, новые в конце', () {
    const a = SavedRef(SavedKind.group, 'A'), b = SavedRef(SavedKind.teacher, 'B'), r = SavedRef(SavedKind.room, 'R');
    expect(orderedSaved(groups: ['A'], teachers: ['B'], rooms: ['R'], order: const []), [a, b, r]);
    expect(orderedSaved(groups: ['A'], teachers: ['B'], rooms: ['R'], order: [r.id, a.id]), [r, a, b]);
    expect(moved([a, b, r], 0, 2), [b, r, a]);
    expect(moved([a, b, r], 2, 0), [r, a, b]);
    final prefs = const Prefs().copyWith(savedGroups: ['A'], savedRooms: ['R'], savedOrder: [r.id], savedLabels: {a.id: 'Лена'}, dayFeed: true);
    final back = Prefs.fromJson(jsonDecode(jsonEncode(prefs.toJson())) as Map<String, dynamic>);
    expect(back.saved, [r, a]);
    expect(back.savedLabels[a.id], 'Лена');
    expect(back.dayFeed, isTrue);
  });

  test('шаги дедлайна сохраняются', () {
    const d = Deadline(id: 'd', title: 'ЛР', due: '2027-01-14', createdAt: '', steps: [DeadlineStep('Код', done: true), DeadlineStep('Отчёт')]);
    final back = Deadline.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
    expect((back.stepsDone, back.steps.last.title), (1, 'Отчёт'));
  });

  test('скрытый предмет пропадает только у своей группы', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final day = DateTime.utc(2026, 10, 22);
    final name = c.model.value!.items(day).first.lesson.subject;
    c.store.setSubject(name, (s) => s.copyWith(hidden: true));
    expect(c.model.value!.items(day).where((x) => x.lesson.subject == name), isEmpty);
    expect(c.ownSubjects, contains(name));
    c.store.setSubject(name, (s) => s.copyWith(hidden: false));
    expect(c.model.value!.items(day).where((x) => x.lesson.subject == name), isNotEmpty);
  });

  test('напоминания: накануне экзамена в 20:00 и после последней пары', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final model = c.model.value!;
    final today = DateTime.utc(2027, 1, 13);
    final now = DateTime.utc(2027, 1, 13, 7).millisecondsSinceEpoch;
    final notes = examNotes(session: upcomingSession(model, today, 0), nowMillis: now);
    expect(notes, isNotEmpty);
    expect(notes.first.title, startsWith('Завтра экзамен в'));
    expect(toMsk(DateTime.fromMillisecondsSinceEpoch(notes.first.at, isUtc: true)).hour, 20);
    final day = DateTime.utc(2026, 10, 22);
    final marks = markNotes(lessons: (d) => countedLessons(model.items(d)).toList(), today: day, nowMillis: day.millisecondsSinceEpoch);
    expect(marks, isNotEmpty);
    final end = countedLessons(model.items(day)).map((x) => x.bell.endMinutes).reduce((a, b) => a > b ? a : b);
    final at = toMsk(DateTime.fromMillisecondsSinceEpoch(marks.first.at, isUtc: true));
    expect(at.hour * 60 + at.minute, end + 10);
  });

  test('виджеты: ближайшие экзамены с готовностью и открытые дедлайны', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 11, 7));
    c.store.setTopics([...addTopics(const [], discrete, 'Графы\nМножества', 't')]);
    c.store.setTopics([c.store.topics.value.first.toggled(), c.store.topics.value.last]);
    c.store.saveDeadline(const Deadline(id: 'b', title: 'Позже', due: '2027-01-20', createdAt: '', time: '09:30'));
    c.store.saveDeadline(const Deadline(id: 'a', title: 'Раньше', due: '2027-01-12', createdAt: ''));
    c.store.saveDeadline(const Deadline(id: 'd', title: 'Сделано', due: '2027-01-12', createdAt: '', done: true));
    final snapshot = widgetSnapshot(c.model.value, c.names, c.clock.value.today, c.store.prefs.value, c.store.selection.value, 1, topics: c.store.topics.value, deadlines: c.store.deadlines.value);
    final exams = (snapshot['exams'] as List).cast<Map<String, dynamic>>();
    expect(exams.any((e) => e['subject'] == discrete && e['ready'] == 50), isTrue);
    expect(exams.every((e) => e['kind'] != 'Консультация'), isTrue);
    expect([for (final d in (snapshot['deadlines'] as List).cast<Map<String, dynamic>>()) (d['title'], d['minute'])], [('Раньше', -1), ('Позже', 570)]);
  });

  test('накануне экзамена приходит одно уведомление, даже если включены оба', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 11, 7));
    c.store.setPrefs((p) => p.copyWith(evening: true, examAlerts: true));
    final bridge = RecordingBridge();
    await WidgetSync(c, bridge).publish();
    final times = [for (final n in bridge.notes.values) n.$1];
    expect(times, isNotEmpty);
    expect(times.toSet(), hasLength(times.length));
    c.store.setPrefs((p) => p.copyWith(evening: false, examAlerts: false));
    await WidgetSync(c, bridge).publish();
    expect(bridge.notes.keys.where((id) => id >= examIdBase), isEmpty);
  });

  testWidgets('ярлык открывает страницу один раз, неизвестное имя не открывается', (tester) async {
    final bridge = RecordingBridge(page: 'rooms');
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, native: bridge, stored: {'preferences': '{"onboarded":true}'});
    await tester.pumpWidget(App(controller: c));
    await settleIsolates(tester);
    expect(find.byType(RoomsPage), findsOneWidget);
    expect(bridge.page, '');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    bridge.page = 'privacy';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.state<NavigatorState>(find.byType(Navigator).first).canPop(), isFalse);
    await unmount(tester);
  });

  testWidgets('отметка в расписании: «Не был» попадает в «Мои пропуски»', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 10, 22, 16));
    await pumpApp(tester, c);
    await tester.pumpAndSettle();
    expect(find.text('Не был'), findsWidgets);
    await tester.tap(find.text('Не был').first);
    await tester.pumpAndSettle();
    expect(c.store.marks.value.single.visit, Visit.absent);
    await tester.ensureVisible(find.text('Был на всех'));
    await tester.tap(find.text('Был на всех'));
    await tester.pumpAndSettle();
    expect(c.store.marks.value.where((m) => m.visit == Visit.absent), hasLength(1));
    expect(c.store.marks.value.length, greaterThan(1));
    await go(tester, '/attendance');
    expect(find.text('Мои пропуски'), findsOneWidget);
    expect(find.text('ПРОПУЩЕНО'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('карточки: «Не знаю» возвращает билет, «Знаю» убирает', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 11, 7));
    c.store.setTopics(addTopics(const [], discrete, 'Графы', 't'));
    await pumpApp(tester, c);
    await go(tester, '/cards?subject=${Uri.encodeQueryComponent(discrete)}');
    await tester.tap(find.text('Не знаю'));
    await tester.pumpAndSettle();
    expect(find.text('Графы'), findsWidgets);
    expect(c.store.topics.value.single.done, isFalse);
    await tester.tap(find.text('Знаю'));
    await tester.pumpAndSettle();
    expect(c.store.topics.value.single.done, isTrue);
    await unmount(tester);
  });

  testWidgets('сохранённые: удаление возвращается кнопкой, своя группа не меняется', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, stored: {'preferences': '{"savedGroups":["ПИ-25б"],"savedRooms":["11.243"],"savedLabels":{"group:ПИ-25б":"Лена"}}'});
    await pumpApp(tester, c);
    await go(tester, '/groups');
    await settleIsolates(tester);
    expect(find.byType(SavedList), findsOneWidget);
    expect(find.text('Лена'), findsOneWidget);
    await tester.drag(find.text('Лена'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.savedGroups, isEmpty);
    await tester.tap(find.text('Вернуть'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.savedGroups, ['ПИ-25б']);
    expect(c.store.prefs.value.savedLabels, {'group:ПИ-25б': 'Лена'});
    await tester.tap(find.text('Лена'));
    await settleIsolates(tester);
    expect(c.store.selection.value.group, 'ПИ-25а');
    await unmount(tester);
  });

  testWidgets('дни подряд: прокрутка меняет выбранный день', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, stored: {'preferences': '{"dayFeed":true}'});
    await pumpApp(tester, c);
    await tester.pumpAndSettle();
    expect(find.byType(DayFeed), findsOneWidget);
    expect(find.textContaining('Сегодня, 23'), findsOneWidget);
    await tester.drag(find.byType(DayFeed), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.textContaining('Сегодня, 23'), findsNothing);
    await tester.drag(find.byType(DayFeed), const Offset(0, 2500));
    await tester.pumpAndSettle();
    expect(find.textContaining('октября'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('обзор в сессию: сверху экзамен, без «Каникул»', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 5, 7));
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('Добавить билеты'), findsOneWidget);
    expect(find.text('Каникулы'), findsNothing);
    await unmount(tester);
  });
}
