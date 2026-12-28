import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/data/share_files.dart';
import 'package:flutter_lab/domain/journal.dart';
import 'package:flutter_lab/ui/class_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const names = ['Абрамов Пётр Ильич', 'Белова Анна Сергеевна', 'Волков Роман', 'Громова Дарья', 'Дёмин Олег', 'Ершова Инна', 'Жуков Лев', 'Зимина Вера', 'Ильин Марк', 'Котова Алла', 'Лапин Юрий', 'Мохов Глеб', 'Носова Ника', 'Орлов Семён'];

class _Sent implements Sharing {
  final texts = <String>[];
  final sent = <ShareFile>[];
  @override
  Future<void> text(String text, {String? title}) async => texts.add(text);
  @override
  Future<void> files(List<ShareFile> files) async => sent.addAll(files);
  @override
  Future<String> save(ShareFile file) async => file.name;
}

Journal filled() {
  final students = [for (final (i, n) in names.indexed) Student(id: 's$i', name: n)];
  var log = const ClassLog(subject: 'Базы данных', group: 'ПИ-25а', labs: 5, added: true);
  for (var i = 0; i < students.length; i++) {
    for (var n = 1; n <= 5 - i % 4; n++) {
      log = log.withLab(['s$i'], n, i % 3 == 0 ? '${5 - n % 3}' : labAccepted);
    }
  }
  log = log.withLab(['s3'], 3, labRework).withVisit('2026-12-14#2', 's1', visitAbsent).withVisit('2026-12-21#2', 's4', visitLate).withVisit('2026-12-21#2', 's2', visitAbsent).withVisit('2026-12-21#2', 's7', visitExcused).withFinal(['s0', 's4'], finalCredit).withFinal(['s3'], finalFail);
  return const Journal().withRoster('ПИ-25а', students).withClass(log);
}

Future<void> open(WidgetTester tester, String page) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(page);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

String classRoute([int tab = 0]) => Uri(path: '/class', queryParameters: {'subject': 'Базы данных', 'group': 'ПИ-25а', 'tab': '$tab'}).toString();

void main() {
  setUpAll(loadFonts);

  Future<AppController> start(WidgetTester tester, {Journal? journal, Sharing? sharing, FakeFiles? files, Map<String, Object> prefs = const {}, Size size = const Size(420, 900)}) async {
    final c = await makeController(group: 'ПИ-25а', now: DateTime.utc(2026, 12, 28, 6), files: files, sharing: sharing ?? _Sent(), stored: {
      'preferences': jsonEncode({'onboarded': true, ...prefs}),
      if (journal != null) 'journal': jsonEncode(journal.toJson()),
    });
    await pumpApp(tester, c);
    await tester.binding.setSurfaceSize(size);
    return c;
  }

  testWidgets('путь преподавателя: группа, список, количество лабораторных, отметка', (tester) async {
    final c = await start(tester);
    await open(tester, '/journal');
    expect(find.text('Групп пока нет'), findsOneWidget);
    await tester.tap(find.text('Добавить группу'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).at(0), 'ПИ-25а');
    await tester.enterText(find.byType(TextField).at(1), 'Базы данных');
    await tester.pump();
    await tester.tap(find.text('Добавить').last);
    await settle(tester);
    await tester.tap(find.text('Добавить студентов'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '1. Белова Анна\n2. Абрамов Пётр');
    await tester.pump();
    await tester.tap(find.text('Добавить 2 студента'));
    await settle(tester);
    expect(c.store.journal.value.roster('ПИ-25а').map((s) => s.name), ['Абрамов Пётр', 'Белова Анна']);
    await tester.tap(find.text('Указать количество'));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.bySemanticsLabel('Лабораторных: больше'));
      await tester.pump();
    }
    await tester.tapAt(const Offset(200, 60));
    await settle(tester);
    expect(c.store.journal.value.of('Базы данных', 'ПИ-25а').labs, 3);
    await tester.tap(find.bySemanticsLabel('Абрамов Пётр, лабораторная 2: не сдана'));
    await settle(tester);
    final log = c.store.journal.value.of('Базы данных', 'ПИ-25а');
    expect(log.labsDone(c.store.journal.value.roster('ПИ-25а').first.id), 1);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('таблица: принять у остальных и вернуть, выбрать оценку', (tester) async {
    final c = await start(tester, journal: filled());
    await open(tester, classRoute());
    ClassLog log() => c.store.journal.value.of('Базы данных', 'ПИ-25а');
    final before = log().doneBy(5, c.store.journal.value.roster('ПИ-25а'));
    await tester.tap(find.bySemanticsLabel(RegExp('^Лабораторная 5, сдали')));
    await settle(tester);
    await tester.tap(find.textContaining('Принять у остальных'));
    await settle(tester);
    expect(log().doneBy(5, c.store.journal.value.roster('ПИ-25а')), 14);
    await tester.tap(find.text('Вернуть'));
    await settle(tester);
    expect(log().doneBy(5, c.store.journal.value.roster('ПИ-25а')), before);
    await tester.tap(find.bySemanticsLabel('Белова Анна Сергеевна, лабораторная 1: Принята'));
    await settle(tester);
    await tester.tap(find.text('Принята на 4'));
    await settle(tester);
    expect(log().lab('s1', 1), '4');
    await unmount(tester);
  });

  testWidgets('посещения и зачёт: отметка по кругу, зачесть допущенным, выгрузка', (tester) async {
    final sent = _Sent();
    final c = await start(tester, journal: filled(), sharing: sent);
    ClassLog log() => c.store.journal.value.of('Базы данных', 'ПИ-25а');
    await open(tester, classRoute(1));
    expect(find.text('Были 12 из 14'), findsOneWidget);
    await tester.tap(find.text('Абрамов П. И.'));
    await tester.pump();
    expect(log().visits['2026-12-21#2']!['s0'], visitAbsent);
    expect(find.text('Были 11 из 14'), findsOneWidget);
    await tester.tap(find.text('Итог'));
    await settle(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await settle(tester);
    await tester.tap(find.textContaining('Зачесть допущенным'));
    await settle(tester);
    expect(log().finals['s8'], finalCredit);
    expect(log().finals['s3'], finalFail);
    expect(log().finals['s1'], isNull);
    await tester.tap(find.bySemanticsLabel('Действия'));
    await settle(tester);
    await tester.tap(find.text('Таблица для Excel'));
    await settle(tester);
    expect(sent.sent.single.name, 'Журнал ПИ-25а.csv');
    expect(utf8.decode(sent.sent.single.bytes), contains('Абрамов Пётр Ильич'));
    await unmount(tester);
  });

  testWidgets('фото листка открывается рядом с таблицей и удаляется', (tester) async {
    final files = FakeFiles()..sheet = '/tmp/sheet.jpg';
    final c = await start(tester, journal: filled(), files: files);
    await open(tester, classRoute());
    await tester.tap(find.bySemanticsLabel('Фото листка'));
    await settle(tester);
    await tester.tap(find.text('Сфотографировать'));
    await settle(tester);
    expect(c.store.journal.value.of('Базы данных', 'ПИ-25а').photos, ['/tmp/sheet.jpg']);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.text('Лабы'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Удалить фото'));
    await settle(tester);
    await tester.tap(find.text('Удалить').last);
    await settle(tester);
    expect(c.store.journal.value.of('Базы данных', 'ПИ-25а').photos, isEmpty);
    expect(files.deleted, ['/tmp/sheet.jpg']);
    expect(find.byType(InteractiveViewer), findsNothing);
    await unmount(tester);
  });

  testWidgets('группы и предметы подставляются из расписания преподавателя, вход есть на обзоре', (tester) async {
    final teacher = loadSeedPackages().firstWhere((p) => p.code == 'ПИ-25а').lessons.firstWhere((l) => l.kind == 'lab' && l.teachers.isNotEmpty).teachers.first.name;
    final c = await start(tester, prefs: {'activeTeacher': teacher, 'savedTeachers': [teacher]});
    for (var i = 0; i < 20 && (c.teacherModel.value?.pkg.lessons ?? const []).isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    c.tab.value = 0;
    await settle(tester);
    expect(find.text('Журнал'), findsOneWidget);
    await open(tester, '/journal');
    final expected = teachClasses(c.teacherModel.value!.pkg.lessons, const Journal());
    expect(expected, isNotEmpty);
    expect(find.text(expected.first.subject), findsWidgets);
    expect(find.text('Выбрать преподавателя'), findsNothing);
    await tester.tap(find.text(expected.first.subject).first);
    await settle(tester);
    expect(find.byType(ClassPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('список из файла и понятная ошибка для неподходящего', (tester) async {
    final files = FakeFiles()..content = (name: 'группа.csv', bytes: Uint8List.fromList(utf8.encode('№;ФИО\n1;Абрамов Пётр\n2;Белова Анна')));
    final c = await start(tester, files: files);
    await open(tester, Uri(path: '/roster', queryParameters: {'group': 'ПИ-25а'}).toString());
    await tester.tap(find.text('Добавить студентов'));
    await settle(tester);
    await tester.tap(find.text('Из файла Word или CSV'));
    await settle(tester);
    expect(find.text('Добавить 2 студента'), findsOneWidget);
    files.content = (name: 'группа.pdf', bytes: Uint8List(4));
    await tester.tap(find.text('Из файла Word или CSV'));
    await settle(tester);
    expect(find.text('Подойдёт файл .docx или .txt'), findsOneWidget);
    await tester.tap(find.text('Добавить 2 студента'));
    await settle(tester);
    expect(c.store.journal.value.roster('ПИ-25а'), hasLength(2));
    await unmount(tester);
  });

  final dir = Platform.environment['SHOT_DIR'];
  for (final (name, theme, size, text) in [('light', 'light', const Size(400, 860), 1.0), ('dark', 'dark', const Size(400, 860), 1.0), ('small', 'light', const Size(320, 700), 1.6)]) {
    testWidgets('журнал помещается на экране: $name', (tester) async {
      final key = GlobalKey();
      final c = await makeController(group: 'ПИ-25а', now: DateTime.utc(2026, 12, 28, 6), stored: {
        'preferences': jsonEncode({'onboarded': true, 'theme': theme, 'seasonal': false}),
        'journal': jsonEncode(filled().toJson()),
      });
      await tester.binding.setSurfaceSize(size);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
      await tester.pump();
      Future<void> save(String shot) async {
        expect(tester.takeException(), isNull, reason: shot);
        if (dir == null) return;
        final image = (await tester.runAsync(() => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.6)))!;
        final data = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.png));
        File('$dir/jr_${name}_$shot.png').writeAsBytesSync(data!.buffer.asUint8List());
      }

      await open(tester, '/journal');
      await save('list');
      for (var tab = 0; tab < 3; tab++) {
        await open(tester, classRoute(tab));
        await save('tab$tab');
      }
      await tester.tap(find.text('Волков Р.').last);
      await settle(tester);
      await save('student');
      await unmount(tester);
    });
  }
}
