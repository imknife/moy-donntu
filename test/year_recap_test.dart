import 'package:flutter/material.dart';
import 'package:flutter_lab/data/share_files.dart';
import 'package:flutter_lab/data/store.dart';
import 'package:flutter_lab/domain/ace.dart';
import 'package:flutter_lab/domain/campus_places.dart';
import 'package:flutter_lab/domain/deadline.dart';
import 'package:flutter_lab/domain/exam_topics.dart';
import 'package:flutter_lab/domain/session_result.dart';
import 'package:flutter_lab/domain/study_log.dart';
import 'package:flutter_lab/domain/year_recap.dart';
import 'package:flutter_lab/ui/fox.dart';
import 'package:flutter_lab/ui/year_art.dart';
import 'package:flutter_lab/ui/year_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'contrast_test.dart' show ratio;
import 'stage5_test.dart' show go;
import 'support.dart';
import 'year_support.dart';

ZachRow _row(String dis, int sem, {int? mark, String word = '', String? date, String form = 'Экзамен'}) =>
    ZachRow(dis: dis, controlForm: form, mark: word, markNumber: mark, sem: sem, course: 1, hours: null, zet: null, teacherName: null, dateExam: date, year: null);

Future<void> _step(WidgetTester tester, int millis) async {
  for (var i = 0; i < millis; i += 40) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void _open(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed('/year');

YearPageState _story(WidgetTester tester) => tester.state<YearPageState>(find.byType(YearPage));

void main() {
  setUpAll(loadFonts);

  test('год и окно показа берутся из даты', () {
    expect(recapYear(DateTime.utc(2026, 12, 25)), 2026);
    expect(recapYear(DateTime.utc(2027, 1, 15)), 2026);
    expect(recapYear(DateTime.utc(2027, 12, 24)), 2026);
    expect(recapYear(DateTime.utc(2027, 12, 25)), 2027);
    expect(recapSeason(DateTime.utc(2026, 12, 24)), isFalse);
    expect(recapSeason(DateTime.utc(2026, 12, 25)), isTrue);
    expect(recapSeason(DateTime.utc(2027, 1, 15)), isTrue);
    expect(recapSeason(DateTime.utc(2027, 1, 16)), isFalse);
  });

  test('считаются только пары, сроки и таймер этого года', () async {
    final c = await yearController();
    final model = c.model.value!;
    final live = yearRecap(
      year: 2026,
      today: DateTime.utc(2027, 1, 10),
      minute: 600,
      items: model.items,
      semesterStart: model.pkg.semesterStart,
      topics: const [ExamTopic(id: '1', subject: 'А', title: 'а', done: true), ExamTopic(id: '2', subject: 'А', title: 'б')],
      deadlines: const [Deadline(id: '1', title: '', due: '2026-12-31', createdAt: '', done: true), Deadline(id: '2', title: '', due: '2027-01-02', createdAt: '', done: true), Deadline(id: '3', title: '', due: '2026-11-02', createdAt: '')],
      study: const [StudyEntry(date: '2026-12-30', subject: 'А', minutes: 50), StudyEntry(date: '2027-01-03', subject: 'А', minutes: 25)],
    );
    final december = yearRecap(year: 2026, today: DateTime.utc(2026, 12, 31), minute: 24 * 60, items: model.items, semesterStart: model.pkg.semesterStart);
    expect(live.pairs, december.pairs);
    expect(live.pairs, greaterThan(100));
    expect(live.weekdays.reduce((a, b) => a + b), live.pairs);
    expect(live.since, 'с сентября');
    expect((live.tickets, live.deadlines, live.studied), (1, 1, 50));
    expect(YearRecap.fromJson(live.toJson()).toJson(), live.toJson());
    expect(yearRecap(year: 2025, today: DateTime.utc(2026, 1, 10), minute: 0).empty, isTrue);
  });

  test('средний балл по датам 2026 года', () {
    final book = ZachBook(studentName: '', avgPoint: null, currentSem: null, share: const [], loadedAt: 0, rows: [
      _row('Старый', 0, mark: 3, date: '2025-06-10'),
      _row('А', 1, mark: 5, date: '2026-01-15T00:00:00'),
      _row('Б', 1, mark: 4),
      _row('В', 2, mark: 4, date: '10.06.2026'),
      _row('Г', 2, word: 'Зачтено', form: 'Зачёт', date: '2026-06-01'),
      _row('Д', 2, word: 'Не зачтено', form: 'Зачёт', date: '2026-06-02'),
      _row('Е', 3, mark: 5, date: '2027-01-12'),
      _row('Ж', 4, mark: 5),
    ]);
    final g = yearGrades(2026, book: book);
    expect(g.marks, {5: 1, 4: 2});
    expect(g.credits, 1);
    expect(g.average, closeTo(13 / 3, 0.001));
    final guest = yearGrades(2026, results: const [ExamResult(subject: 'А', kind: 'exam', mark: 4, date: '2026-12-29'), ExamResult(subject: 'Б', kind: 'exam', mark: 5, date: '2027-01-12'), ExamResult(subject: 'В', kind: 'exam', mark: 5)]);
    expect(guest.marks, {4: 1});
    expect(yearGrades(2026).empty, isTrue);
  });

  test('страницы без данных пропускаются, оценок на картинке по умолчанию нет', () {
    final few = [for (final p in yearPages(const YearRecap(year: 2026, tickets: 3), const YearGrades(), const {})) p.scene];
    expect(few, [YearScene.intro, YearScene.tickets, YearScene.type, YearScene.wish, YearScene.share]);
    const grades = YearGrades(marks: {5: 1});
    expect(yearFacts(yearSample, grades).any((f) => f.label.contains('балл')), isFalse);
    expect(yearFacts(yearSample, grades, grades: true).first.label, 'средний балл');
    expect(yearFacts(yearSample, grades, grades: true), hasLength(6));
    expect(yearType(const YearRecap(year: 2026)).title, 'Исследователь');
    expect(yearType(const YearRecap(year: 2026, tickets: 60)).title, 'Ходячий билет');
    expect(yearType(const YearRecap(year: 2026, walked: 90000)).title, 'Кругосветник');
    expect(YearRecap.fromJson(const YearRecap(year: 2026, walked: 1200).toJson()).walked, 1200);
    expect(YearRecap.fromJson(const {'year': 2026, 'windows': 40}).walked, 0);
    expect((kilometers(640), kilometers(18400), kilometers(120000)), ('640\u00a0м', '18,4\u00a0км', '120\u00a0км'));
  });

  test('снимок года переживает новый семестр и перезапуск', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    AppStore.fromPreferences(sp).setYears(const YearBook().keep(yearSample).hide(2026));
    final back = AppStore.fromPreferences(sp).years.value;
    expect(back.hidden, 2026);
    expect(back.pick(const YearRecap(year: 2026), DateTime.utc(2027, 3, 1)).pairs, yearSample.pairs);
    expect(YearBook.fromJson(const {'saved': 5}).saved, isEmpty);
  });

  test('контраст итогов', () {
    for (var i = 0; i <= 20; i++) {
      final tone = yearTone(i / 20);
      expect(ratio(yearInk, tone.behind(0.7)), greaterThanOrEqualTo(4.5), reason: '$i');
      expect(ratio(yearAccent, tone.behind(0.7)), greaterThanOrEqualTo(4.5), reason: '$i');
      expect(ratio(yearSnowInk, tone.snow), greaterThanOrEqualTo(4.5), reason: '$i');
      expect(ratio(const Color(foxCoat), tone.near), greaterThanOrEqualTo(3), reason: '$i');
    }
  });

  testWidgets('карточка в «Обзоре» открывает итоги и скрывается крестиком', (tester) async {
    final c = await yearController();
    await pumpApp(tester, c);
    c.tab.value = 0;
    await _step(tester, 500);
    final card = find.text('Твой год в ДонНТУ');
    await tester.scrollUntilVisible(card, 200, scrollable: find.byType(Scrollable).first);
    await _step(tester, 400);
    expect(tester.getTopLeft(card).dy, greaterThan(tester.getTopLeft(find.text('Мои пропуски').first).dy));
    await tester.tap(card);
    await _step(tester, 600);
    expect(find.byType(YearPage), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Закрыть'));
    await _step(tester, 600);
    expect(find.byType(YearPage), findsNothing);
    await tester.tap(find.bySemanticsLabel('Скрыть итоги'));
    await _step(tester, 300);
    expect(card, findsNothing);
    expect(c.store.years.value.saved[2026]!.pairs, greaterThan(100));
    await go(tester, '/badges');
    expect(find.text('Итоги 2026'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('карточки нет до 25 декабря и после 15 января', (tester) async {
    for (final now in [DateTime.utc(2026, 12, 24, 8), DateTime.utc(2027, 1, 16, 8)]) {
      final c = await yearController(now: now);
      await pumpApp(tester, c);
      c.tab.value = 0;
      await _step(tester, 500);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -500));
        await _step(tester, 80);
        expect(find.text('Твой год в ДонНТУ'), findsNothing);
      }
      await unmount(tester);
    }
  });

  testWidgets('касания, удержание, свайп вниз и автопереход', (tester) async {
    final c = await yearController();
    await pumpApp(tester, c);
    _open(tester);
    await _step(tester, 600);
    expect(_story(tester).at, 0);
    await tester.tapAt(const Offset(350, 500));
    await _step(tester, 200);
    expect(_story(tester).at, 1);
    await tester.tapAt(const Offset(40, 500));
    await _step(tester, 200);
    expect(_story(tester).at, 0);
    final hold = await tester.startGesture(const Offset(300, 500));
    await _step(tester, 9000);
    expect(_story(tester).at, 0);
    await hold.up();
    await _step(tester, 200);
    expect(_story(tester).at, 0);
    await _step(tester, 7000);
    expect(_story(tester).at, 1);
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 60));
    await _step(tester, 200);
    expect(find.byType(YearPage), findsOneWidget);
    await tester.dragFrom(const Offset(200, 300), const Offset(0, 320));
    await _step(tester, 700);
    expect(find.byType(YearPage), findsNothing);
    await unmount(tester);
  });

  testWidgets('без движения страницы стоят, крупный текст помещается', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final size in const [Size(320, 560), Size(420, 900)]) {
      final c = await yearController();
      await pumpApp(tester, c);
      await go(tester, '/year');
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      final story = _story(tester);
      for (var i = 0; i < story.pages.length; i++) {
        story.show(i);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size ${story.pages[i].scene}');
        expect(tester.hasRunningAnimations, isFalse);
      }
      await unmount(tester);
    }
  });

  testWidgets('картинка 1080×1920 уходит в «Поделиться»', (tester) async {
    final sharing = _Sharing();
    final c = await yearController(sharing: sharing);
    await pumpApp(tester, c);
    _open(tester);
    await _step(tester, 600);
    final story = _story(tester);
    story.show(story.pages.length - 1);
    await _step(tester, 1200);
    await tester.tap(find.text('Поделиться'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await _step(tester, 200);
    final file = sharing.sent.single;
    expect(file.name, 'itogi-2026.png');
    expect(file.bytes.buffer.asByteData().getUint32(16), 1080);
    expect(file.bytes.buffer.asByteData().getUint32(20), 1920);
    await unmount(tester);
  });
}

class _Sharing implements Sharing {
  final List<ShareFile> sent = [];

  @override
  Future<void> files(List<ShareFile> files) async => sent.addAll(files);

  @override
  Future<String> save(ShareFile file) async => '';

  @override
  Future<void> text(String text, {String? title}) async {}
}
