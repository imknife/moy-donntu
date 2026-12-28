import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_lab/ui/fox.dart';
import 'package:flutter_lab/ui/fox_actor.dart';
import 'package:flutter_lab/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _titles = {
  FoxMode.stand: 'стоит',
  FoxMode.sit: 'сидит',
  FoxMode.watch: 'смотрит',
  FoxMode.wave: 'машет',
  FoxMode.jump: 'прыгает',
  FoxMode.read: 'читает',
  FoxMode.sad: 'грустит',
  FoxMode.sleep: 'спит',
  FoxMode.push: 'толкает',
  FoxMode.run: 'бежит',
};

void _label(Canvas canvas, String text, Offset at, Color color) {
  (TextPainter(text: TextSpan(text: text, style: T.captionSemi.copyWith(color: color)), textDirection: TextDirection.ltr)..layout()).paint(canvas, at);
}

Future<void> _save(WidgetTester tester, String path, Size size, void Function(Canvas canvas) paint, {double ratio = 2}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio);
  paint(canvas);
  final picture = recorder.endRecording();
  await tester.runAsync(() async {
    final image = await picture.toImage((size.width * ratio).round(), (size.height * ratio).round());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  for (final pal in [Pal.light, Pal.darkPal]) {
    final theme = pal.dark ? 'dark' : 'light';
    testWidgets('позы лисёнка $theme (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      const cell = Size(150, 150);
      await _save(tester, '$dir/fox_poses_$theme.png', Size(cell.width * 5, cell.height * 2), (canvas) {
        canvas.drawRect(const Rect.fromLTWH(0, 0, 750, 300), Paint()..color = pal.background);
        for (final (i, mode) in _titles.keys.indexed) {
          final x = (i % 5) * cell.width, y = (i ~/ 5) * cell.height;
          canvas.drawLine(Offset(x + 10, y + 121), Offset(x + 140, y + 121), Paint()..color = pal.axis);
          canvas.save();
          canvas.translate(x + 38, y + 121 - foxGround * 1.6);
          canvas.scale(1.6);
          final lift = mode == FoxMode.jump ? 16.0 : 0.0;
          canvas.translate(0, -lift);
          paintFox(canvas, FoxLook(mode: mode, time: mode == FoxMode.jump ? 0.5 : 0.6, phase: 0.3, gait: mode == FoxMode.run ? 1 : 0, outfit: i.isEven ? 'santa' : 'scarf', gift: mode == FoxMode.sit));
          canvas.restore();
          _label(canvas, _titles[mode]!, Offset(x + 12, y + 128), pal.text);
        }
      });
      for (final (name, gait) in [('walk', 0.0), ('run', 1.0)]) {
        const frames = 12;
        await _save(tester, '$dir/fox_${name}_$theme.png', const Size(130.0 * 6, 260), (canvas) {
          canvas.drawRect(const Rect.fromLTWH(0, 0, 780, 260), Paint()..color = pal.background);
          for (var i = 0; i < frames; i++) {
            final x = (i % 6) * 130.0, y = (i ~/ 6) * 130.0;
            canvas.save();
            canvas.clipRect(Rect.fromLTWH(x, y, 130, 130));
            canvas.drawLine(Offset(x, y + 112), Offset(x + 130, y + 112), Paint()..color = pal.axis);
            final slide = i / frames * strideOf(gait) * 1.6;
            for (var m = -2; m < 8; m++) {
              final mark = x + (m * 30.0) - slide % 30;
              if (mark > x && mark < x + 130) canvas.drawRect(Rect.fromLTWH(mark, y + 113, 3, 4), Paint()..color = pal.muted);
            }
            canvas.save();
            canvas.translate(x + 17, y + 112 - foxGround * 1.6);
            canvas.scale(1.6);
            paintFox(canvas, FoxLook(mode: FoxMode.run, phase: i / frames, gait: gait));
            canvas.restore();
            canvas.restore();
          }
        });
      }
      final actor = FoxActor(scale: 1.4, x: 60)..play(const [FoxDo(FoxMode.sit, 0.3), FoxGo(700, run: true), FoxDo(FoxMode.wave, 0.9), FoxHop(), FoxDo(FoxMode.sad, 0.7), FoxDo(FoxMode.read, 0.8), FoxDo(FoxMode.sleep, 1.2)]);
      await _save(tester, '$dir/fox_change_$theme.png', const Size(1000, 1100), (canvas) {
        canvas.drawRect(const Rect.fromLTWH(0, 0, 1000, 1100), Paint()..color = pal.background);
        var shown = 0;
        for (var frame = 0; frame < 1000 && shown < 80; frame++) {
          actor.advance(1 / 60);
          if (frame % 6 != 0) continue;
          final x = (shown % 10) * 100.0, y = (shown ~/ 10) * 135.0;
          canvas.save();
          canvas.clipRect(Rect.fromLTWH(x, y, 100, 135));
          canvas.drawLine(Offset(x, y + 116), Offset(x + 100, y + 116), Paint()..color = pal.axis);
          actor.paint(canvas, y + 116, shiftX: x + 46 - actor.x);
          canvas.restore();
          shown++;
        }
      });
    });
  }
}
