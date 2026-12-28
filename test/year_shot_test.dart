import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/domain/year_recap.dart';
import 'package:flutter_lab/ui/year_art.dart';
import 'package:flutter_lab/ui/year_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';
import 'year_support.dart';

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  for (final theme in ['light', 'dark']) {
    testWidgets('снимки итогов $theme (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      final key = GlobalKey();
      final c = await yearController(theme: theme);
      await tester.binding.setSurfaceSize(const Size(400, 860));
      tester.view.padding = FakeViewPadding(top: 34 * tester.view.devicePixelRatio, bottom: 20 * tester.view.devicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<void> step(int millis) async {
        for (var i = 0; i < millis; i += 25) {
          await tester.pump(const Duration(milliseconds: 25));
        }
      }

      Future<ui.Image> grab(double ratio) async => (await tester.runAsync(() => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio)))!;

      Future<void> save(ui.Image image, String name) => tester.runAsync(() async {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
          });

      Future<void> sheet(List<ui.Image> images, int columns, String name) async {
        final w = images.first.width.toDouble() + 12, h = images.first.height.toDouble() + 12;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        final rows = (images.length / columns).ceil();
        canvas.drawRect(Rect.fromLTWH(0, 0, w * columns, h * rows), Paint()..color = const Color(0xFF808080));
        for (final (i, image) in images.indexed) {
          canvas.drawImage(image, Offset((i % columns) * w + 6, (i ~/ columns) * h + 6), Paint());
        }
        final whole = (await tester.runAsync(() => recorder.endRecording().toImage((w * columns).round(), (h * rows).round())))!;
        await save(whole, name);
      }

      await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      await step(1000);
      c.tab.value = 0;
      await step(600);
      await tester.scrollUntilVisible(find.text('Твой год в ДонНТУ'), 200, scrollable: find.byType(Scrollable).first);
      await step(2600);
      await save(await grab(2), 'year_card_$theme');
      await tester.tap(find.text('Твой год в ДонНТУ'));
      await step(300);
      final story = tester.state<YearPageState>(find.byType(YearPage));
      final strip = <ui.Image>[];
      for (var i = 0; i < 12; i++) {
        await step(425);
        strip.add(await grab(0.8));
      }
      await sheet(strip, 6, 'year_strip_$theme');
      final all = <ui.Image>[];
      for (var i = 0; i < story.pages.length; i++) {
        story.show(i);
        await step(i == story.pages.length - 1 ? 1600 : 5000);
        if (i == story.pages.length - 1) {
          await tester.tap(find.text('Средний балл на картинке'.replaceFirst('на ', 'на\u00A0')));
          await step(400);
        }
        all.add(await grab(1.3));
      }
      await sheet(all.sublist(0, 7), 4, 'year_pages_1_$theme');
      await sheet(all.sublist(7), 4, 'year_pages_2_$theme');
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.binding.setSurfaceSize(const Size(320, 600));
      await step(200);
      final large = <ui.Image>[];
      for (final i in [0, 4, 5, 6, story.pages.length - 3, story.pages.length - 1]) {
        story.show(i);
        await step(4400);
        large.add(await grab(1.2));
      }
      await sheet(large, 6, 'year_large_text_$theme');
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      final bytes = await tester.runAsync(() => yearImage(yearSample, const YearGrades(marks: {5: 4, 4: 3}, credits: 6), outfit: 'santa', dark: theme == 'dark'));
      File('$dir/year_share_$theme.png').writeAsBytesSync(bytes!);
      await unmount(tester);
    });
  }
}
