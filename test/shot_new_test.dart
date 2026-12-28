import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/ui/appearance.dart' show accentPresets;
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  for (final theme in ['light', 'dark']) {
    testWidgets('снимки новых экранов $theme (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      final key = GlobalKey();
      Future<void> shot(String name) async {
        await settleIsolates(tester);
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.5);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/${theme}_$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      }

      const subject = 'Дискретная математика';
      final c = await makeController(
        group: 'ПИ-25а',
        subgroup: 1,
        now: DateTime.utc(2027, 1, 13, 7),
        stored: {
          'preferences': jsonEncode({'theme': theme, 'onboarded': true, 'savedGroups': ['ПИ-25б', 'ИВТ-25'], 'savedTeachers': ['Рычка О.В.'], 'savedRooms': ['11.243'], 'savedLabels': {'teacher:Рычка О.В.': 'Научрук'}}),
          'subjects': jsonEncode({'Программирование': {'short': 'Прога', 'color': accentPresets[2], 'labsTotal': 8, 'labsDone': 3, 'missLimit': 6}}),
          'exam-results': jsonEncode([{'subject': 'Иностранный язык', 'kind': 'credit', 'mark': 1}]),
          'deadlines': jsonEncode([{'id': 'd', 'title': 'Лабораторная 4', 'due': '2027-01-14', 'createdAt': '', 'subject': subject, 'steps': [{'title': 'Код', 'done': true}, {'title': 'Отчёт'}]}]),
          'exam-topics': jsonEncode([for (final (i, t) in ['Множества', 'Графы', 'Деревья', 'Автоматы'].indexed) {'id': 't$i', 'subject': subject, 'title': t, 'done': i == 0, if (i == 1) 'due': '2027-01-13', 'answer': 'Ответ на билет'}]),
          'study-log': jsonEncode([{'date': '2027-01-13', 'subject': subject, 'minutes': 75}]),
          'asked': jsonEncode([{'id': 'a', 'subject': subject, 'date': '2027-01-13', 'text': 'Доказать теорему Эйлера'}]),
        },
      );
      await tester.binding.setSurfaceSize(const Size(420, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
      await tester.pump();
      await shot('schedule');
      final handle = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Обзор'));
      await shot('overview');
      handle.dispose();
      for (final (name, route) in [
        ('groups', '/groups'),
        ('session', '/session'),
        ('exam', '/exam?subject=${Uri.encodeQueryComponent(subject)}'),
        ('subject', '/subject?name=${Uri.encodeQueryComponent(subject)}'),
        ('compare', '/compare'),
        ('attendance', '/attendance'),
        ('cards', '/cards?subject=${Uri.encodeQueryComponent(subject)}'),
        ('ticket', '/ticket?subject=${Uri.encodeQueryComponent(subject)}'),
        ('results', '/results'),
        ('mock', '/mock?subject=${Uri.encodeQueryComponent(subject)}'),
        ('focus', '/focus?subject=${Uri.encodeQueryComponent(subject)}'),
        ('recap', '/recap'),
        ('rooms', '/rooms'),
        ('subjects', '/subjects'),
        ('deadlines', '/deadlines'),
        ('room', '/room?room=11.243&date=2027-01-13'),
        ('appearance', '/appearance-more'),
        ('notify', '/notification-settings'),
        ('badges', '/badges'),
        ('own', '/own-lessons'),
        ('reminders', '/reminders'),
        ('teacher', '/teacher?name=${Uri.encodeQueryComponent('Рычка О.В.')}'),
        ('search', '/search'),
        ('calendar', '/calendar'),
      ]) {
        await go(tester, route);
        await shot(name);
        if (name == 'exam') {
          await tester.tap(find.bySemanticsLabel('Добавить билеты'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '1. Множества\nСовокупность объектов\n2. Графы\n3. Деревья\n4. Автоматы\n5. Языки');
          await shot('exam_import');
          await tester.tap(find.bySemanticsLabel('Закрыть'));
          await tester.pumpAndSettle();
        }
        if (name == 'own') {
          await tester.tap(find.text('Добавить'));
          await shot('own_sheet');
          await tester.tap(find.bySemanticsLabel('Закрыть'));
          await tester.pumpAndSettle();
        }
      }
      await go(tester, '/lesson?date=2027-01-14&group=ПИ-25а&sub=1&slot=0&key=${Uri.encodeQueryComponent(c.model.value!.items(DateTime.utc(2027, 1, 14)).first.key)}');
      await shot('lesson');
      final day = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 14, 3, 30), stored: {
        'preferences': jsonEncode({'theme': theme, 'onboarded': true, 'startScreen': 'home'}),
        'exam-topics': jsonEncode([for (final (i, t) in ['Множества', 'Графы'].indexed) {'id': 't$i', 'subject': subject, 'title': t, 'done': i == 0}]),
        'exam-results': jsonEncode([]),
      });
      await tester.pumpWidget(RepaintBoundary(key: key, child: App(key: UniqueKey(), controller: day)));
      await tester.pump();
      final third = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Обзор'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Взять с собой'));
      await shot('exam_day');
      third.dispose();
      final study = await makeController(
        group: 'ПИ-25а',
        subgroup: 1,
        now: DateTime.utc(2026, 10, 23, 9),
        stored: {
          'preferences': jsonEncode({'theme': theme, 'onboarded': true}),
          'subjects': jsonEncode({'Алгоритмы и структуры данных': {'short': 'АСД', 'color': accentPresets[2], 'missLimit': 6, 'extraMisses': 2}}),
        },
      );
      await tester.pumpWidget(RepaintBoundary(key: key, child: App(key: UniqueKey(), controller: study)));
      await tester.pump();
      await shot('study');
      final second = tester.ensureSemantics();
      await tester.tap(find.bySemanticsLabel('Обзор'));
      await shot('study_overview');
      await tester.tap(find.bySemanticsLabel('Расписание'));
      await tester.pumpAndSettle();
      second.dispose();
      final item = study.model.value!.items(DateTime.utc(2026, 10, 23)).first;
      await tester.longPress(find.text('АСД').evaluate().isEmpty ? find.text(item.lesson.subject).first : find.text('АСД').first);
      await shot('study_menu');
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      study.store.setPrefs((p) => p.copyWith(dayFeed: true));
      await shot('study_feed');
      await go(tester, '/attendance');
      await shot('study_attendance');
      await go(tester, '/deadlines?new=1');
      await shot('study_deadline_sheet');
      await unmount(tester);
    });
  }
}
