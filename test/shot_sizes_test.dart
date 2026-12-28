import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/ui/derived.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  for (final (theme, width, scale) in [('light', 320.0, 1.0), ('dark', 320.0, 1.6), ('light', 412.0, 1.6), ('dark', 412.0, 1.0)]) {
    testWidgets('снимки размеров $theme $width $scale (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      final key = GlobalKey();
      final small = <String>{};
      void measure(String page) {
        for (final e in find.byType(Tap).hitTestable().evaluate()) {
          final tap = e.widget as Tap;
          final size = (e.renderObject! as RenderBox).size;
          if (size.width < 43.9 || size.height < 43.9) small.add('$page | ${tap.label ?? tap.child.runtimeType} | ${size.width.toStringAsFixed(0)}x${size.height.toStringAsFixed(0)}');
        }
      }

      Future<void> shot(String name) async {
        await settleIsolates(tester);
        measure(name);
        final error = tester.takeException();
        if (error != null) small.add('ERROR $name ${error.toString().split('\n').first}');
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.5);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$dir/${theme}_${width.round()}_${scale}_$name.png').writeAsBytesSync(data!.buffer.asUint8List());
        });
      }

      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.binding.setSurfaceSize(Size(width, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<void> tour(String prefix, DateTime now, List<String> routes) async {
        final c = await makeController(
          group: 'ПИ-25а',
          subgroup: 1,
          now: now,
          stored: {
            'preferences': jsonEncode({'theme': theme, 'onboarded': true}),
            'deadlines': jsonEncode([{'id': 'd', 'title': 'Лабораторная 4', 'due': '${now.year}-${'${now.month}'.padLeft(2, '0')}-28', 'createdAt': '', 'subject': 'Дискретная математика', 'steps': [{'title': 'Код', 'done': true}, {'title': 'Отчёт'}]}]),
            'exam-topics': jsonEncode([for (final (i, t) in ['Множества', 'Графы', 'Деревья', 'Автоматы'].indexed) {'id': 't$i', 'subject': 'Дискретная математика', 'title': t, 'done': i == 0, 'answer': 'Ответ на билет'}]),
          },
        );
        await tester.pumpWidget(RepaintBoundary(key: key, child: App(key: UniqueKey(), controller: c)));
        await tester.pump();
        await shot('${prefix}schedule');
        for (final (name, tab) in [('overview', 0), ('services', 2), ('profile', 3)]) {
          c.tab.value = tab;
          await shot('$prefix$name');
        }
        c.tab.value = 1;
        await tester.pumpAndSettle();
        for (final (name, mode) in [('week', 'Неделя'), ('month', 'Месяц')]) {
          await tester.tap(find.text(mode));
          await shot('$prefix$name');
        }
        for (final route in routes) {
          await go(tester, route);
          await shot('$prefix${route.replaceAll(RegExp(r'[^a-z-]'), '')}');
        }
        await unmount(tester);
      }

      final subject = Uri.encodeQueryComponent('Дискретная математика');
      await tour('autumn_', DateTime.utc(2026, 10, 23, 9), ['/attendance', '/deadlines', '/exam?subject=$subject', '/subject?name=$subject', '/rooms', '/room?room=11.243&date=2026-10-23', '/session', '/settings', '/search', '/load', '/groups', '/results']);
      await tour('march_', DateTime.utc(2027, 3, 10, 9), ['/session', '/attendance', '/load', '/academic', '/subjects']);
      File('$dir/${theme}_${width.round()}_${scale}_small.txt').writeAsStringSync((small.toList()..sort()).join('\n'));
    });
  }
}
