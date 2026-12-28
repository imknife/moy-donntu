import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/session_items.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage3_pages_test.dart' show signedIn;
import 'stage5_test.dart' show go;
import 'support.dart';
import 'widget_sync_test.dart' show RecordingBridge;

void main() {
  final dir = Platform.environment['SHOT_DIR'];
  setUpAll(loadFonts);

  for (final theme in ['light', 'dark']) {
    testWidgets('снимки кабинета $theme (только при SHOT_DIR)', (tester) async {
      if (dir == null) return;
      final key = GlobalKey();
      Future<void> shot(String name) async {
        await settleIsolates(tester);
        await tester.runAsync(() async {
          final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.5);
          File('$dir/${theme}_$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      final (secrets, records) = await signedIn();
      final now = DateTime.utc(2026, 12, 28, 9);
      final probe = await makeController(group: 'ПИ-25а', subgroup: 1, now: now);
      final credits = [for (final x in sessionItems(probe.model.value!)) if (x.lesson.lesson.kind == 'credit') x.lesson.lesson.subject];
      final lectures = {for (final l in probe.model.value!.pkg.lessons) if (l.kind == 'lecture') l.subject}.take(3).toList();
      records.data['personal:ds:ace:zach'] = jsonEncode({
        'studentName': 'Студент',
        'currentSem': 3,
        'loadedAt': 1,
        'share': <Object>[],
        'rows': [{'dis': credits.first, 'controlForm': 'Зачет', 'mark': 'Зачет', 'markNumber': 7, 'sem': 3, 'course': 2, 'dateExam': '25.12.2026'}],
      });
      records.data['personal:ds:ace:passes'] = jsonEncode({
        'percent': 97,
        'totalHours': 120,
        'loadedAt': 1,
        'items': [
          {'subject': lectures[0], 'type': 'Лек', 'date': '2026-09-07', 'hours': 2, 'value': 'Н'},
          {'subject': lectures[1], 'type': 'Лаб', 'date': '2026-10-14', 'hours': 2, 'value': 'Б'},
          {'subject': lectures[2], 'type': 'Лек', 'date': '2026-11-03', 'hours': 1, 'value': 'О'},
        ],
      });
      records.data['personal:ds:ace:feed'] = jsonEncode({
        'absences': 1,
        'unread': 2,
        'loadedAt': 1,
        'items': [
          {'id': '1', 'category': 'Зачетная книжка', 'kind': 'grade', 'text': 'Вам 25.12.2026 выставлена оценка «Зачтено» за зачет по дисциплине «${credits.first}» за 2 курс 3 семестр', 'isNew': true},
          {'id': '2', 'category': 'Журналы', 'kind': 'absence', 'text': 'Вам выставлен пропуск по дисциплине "${lectures[0]}" за 07.09.2026', 'isNew': true},
        ],
      });
      final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: now, secrets: secrets, records: records, native: RecordingBridge(), stored: {'preferences': jsonEncode({'theme': theme, 'onboarded': true})});
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(RepaintBoundary(key: key, child: App(controller: c)));
      await tester.pumpAndSettle();
      for (final page in ['attendance', 'results', 'notifications', 'cabinet', 'notification-settings', 'focus?rest=1']) {
        await go(tester, '/$page');
        await shot('cab_${page.split('?').first}');
        if (page == 'results') {
          await tester.tap(find.text(credits.first).first);
          await shot('cab_result_sheet');
          await tester.tapAt(const Offset(200, 20));
          await tester.pumpAndSettle();
        }
        tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
        await tester.pumpAndSettle();
      }
      await unmount(tester);
      await tester.pump(const Duration(seconds: 30));
    });
  }
}
