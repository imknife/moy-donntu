import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _discrete = 'Дискретная математика';

Map<String, Object> _stored(String theme, List<String> items, Map<String, int> opened) => {
      'preferences': jsonEncode({'theme': theme, 'onboarded': true, 'savedGroups': ['ПИ-25б', 'ИВТ-25'], 'savedTeachers': ['Рычка О.В.'], 'savedRooms': ['11.243']}),
      'deadlines': jsonEncode([
        {'id': 'd', 'title': 'Лабораторная 4', 'due': '2026-12-29', 'createdAt': '', 'subject': _discrete},
        for (var i = 0; i < 7; i++) {'id': 'x$i', 'title': 'Сдано $i', 'due': '2026-12-01', 'createdAt': '', 'done': true},
      ]),
      'exam-topics': jsonEncode([for (var i = 0; i < 14; i++) {'id': 't$i', 'subject': _discrete, 'title': 'Билет $i', 'done': true}]),
      'notes': jsonEncode([{'id': 'n', 'kind': 'free', 'title': 'Вопросы', 'text': 'Спросить про курсовую', 'createdAt': '2026-12-20T10:00:00.000Z', 'updatedAt': '2026-12-20T10:00:00.000Z'}]),
      'visits': jsonEncode({'last': '2026-12-26', 'streak': 9, 'best': 31, 'total': 74}),
      'season': jsonEncode({'last': '2026-12-26', 'items': items, 'opened': opened, 'pats': 12}),
    };

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  final seasons = {
    'ny': (DateTime.utc(2026, 12, 27, 8), ['antlers', 'tangerine', 'ball', 'gingerbread', 'fir'], {'newYear': 6}),
    'spring': (DateTime.utc(2027, 4, 10, 8), ['antlers', 'tangerine', 'ball', 'gingerbread', 'fir', 'bow', 'bell', 'beanie', 'mitten', 'snowdrop', 'wreath', 'tulip', 'butterfly'], {'newYear': 7, 'winter': 2, 'spring': 5}),
  };
  for (final e in seasons.entries) {
    for (final theme in ['light', 'dark']) {
      testWidgets('снимки сезона ${e.key} $theme (только при SHOT_DIR)', (tester) async {
        if (dir == null) return;
        final key = GlobalKey();
        final (now, items, opened) = e.value;
        final AppController c = await makeController(group: 'ПИ-25а', subgroup: 1, now: now, stored: _stored(theme, items, opened));
        await tester.binding.setSurfaceSize(const Size(400, 860));
        tester.view.padding = FakeViewPadding(top: 34 * tester.view.devicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        Future<void> step(int millis) async {
          for (var i = 0; i < millis; i += 50) {
            await tester.pump(const Duration(milliseconds: 50));
          }
        }

        Future<void> shot(String name) async {
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/${e.key}_${theme}_$name.png').writeAsBytesSync(data!.buffer.asUint8List());
          });
        }

        Future<void> settle() async {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
          await step(1000);
        }

        await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
        await settle();
        await step(3500);
        await shot('schedule');
        c.tab.value = 0;
        await settle();
        await step(2500);
        await shot('overview');
        await tester.drag(find.byType(ListView).first, const Offset(0, -1600));
        await step(6500);
        await shot('overview_end');
        c.tab.value = 2;
        await settle();
        await shot('services');
        c.tab.value = 3;
        await settle();
        await step(2600);
        await shot('profile');
        Future<void> open(String route, String name) async {
          final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
          navigator.pushNamed(route);
          await settle();
          await shot(name);
        }

        await open('/groups', 'groups');
        await open('/session', 'session');
        await open('/appearance-theme', 'theme');
        await open('/appearance', 'appearance');
        await open('/badges', 'badges');
        await tester.tap(find.text('Подарок дня'));
        await step(700);
        await shot('gift_open');
        await step(1500);
        await shot('gift');
        await tester.tap(find.bySemanticsLabel('Закрыть'));
        await step(700);
        await tester.drag(find.byType(ListView).last, const Offset(0, -700));
        await step(900);
        await shot('badges_seasonal');
        await tester.drag(find.byType(ListView).last, const Offset(0, -900));
        await step(900);
        await shot('collection');
        await tester.drag(find.byType(ListView).last, const Offset(0, 1800));
        await step(900);
        await tester.tap(find.text('Месяц подряд'));
        await step(900);
        await shot('badge');
        await unmount(tester);
      });
    }
  }
}
