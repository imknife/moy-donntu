import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  final scenes = <String, ({DateTime now, bool season, String theme, Size size, double text})>{
    'winter_light': (now: DateTime.utc(2026, 12, 28, 5), season: true, theme: 'light', size: const Size(400, 860), text: 1),
    'winter_dark': (now: DateTime.utc(2026, 12, 28, 5), season: true, theme: 'dark', size: const Size(400, 860), text: 1),
    'study_light': (now: DateTime.utc(2026, 11, 10, 7), season: false, theme: 'light', size: const Size(400, 860), text: 1),
    'study_dark': (now: DateTime.utc(2026, 11, 10, 7), season: false, theme: 'dark', size: const Size(400, 860), text: 1),
    'small_text': (now: DateTime.utc(2026, 12, 28, 5), season: true, theme: 'light', size: const Size(320, 700), text: 1.6),
  };
  for (final e in scenes.entries) {
    testWidgets('снимок обзора ${e.key} (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      final s = e.value;
      final key = GlobalKey();
      final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: s.now, stored: {
        'preferences': jsonEncode({'theme': s.theme, 'onboarded': true, 'seasonal': s.season}),
        'deadlines': jsonEncode([
          {'id': 'a', 'title': 'Лабораторная 4', 'subject': 'Компьютерная электроника', 'due': s.season ? '2026-12-29' : '2026-11-12', 'createdAt': ''},
          {'id': 'b', 'title': 'Реферат', 'due': s.season ? '2027-01-15' : '2026-11-20', 'createdAt': ''},
        ]),
      });
      await tester.binding.setSurfaceSize(s.size);
      tester.platformDispatcher.textScaleFactorTestValue = s.text;
      tester.view.padding = FakeViewPadding(top: 34 * tester.view.devicePixelRatio, bottom: 20 * tester.view.devicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetPadding);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Future<void> save(String name) async {
        final image = (await tester.runAsync(() => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.6)))!;
        final data = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.png));
        File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      }

      await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
      c.tab.value = 0;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await save('ov_${e.key}');
      await tester.drag(find.byKey(const ValueKey('overview')), const Offset(0, -1600));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await save('ov_${e.key}_end');
      await unmount(tester);
    });
  }
}
