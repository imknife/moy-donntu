import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/ui/deadlines_page.dart';
import 'package:flutter_lab/ui/derived.dart';
import 'package:flutter_lab/ui/motion.dart';
import 'package:flutter_lab/ui/sheet.dart';
import 'package:flutter_lab/ui/theme.dart';
import 'package:flutter_lab/ui/week_month.dart';
import 'package:flutter_lab/ui/week_slide.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _frame = Duration(milliseconds: 16);

Future<void> frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(_frame);
  }
}

Future<int> settleTime(WidgetTester tester) async {
  var spent = 0;
  while (tester.hasRunningAnimations && spent < 5000) {
    await tester.pump(_frame);
    spent += 16;
  }
  return spent;
}

NavigatorState navigatorOf(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first);

Future<void> openPlain(WidgetTester tester, {bool motion = true}) async {
  MotionPolicy.enabled = motion;
  addTearDown(() => MotionPolicy.enabled = true);
  await tester.pumpWidget(const PalScope(pal: Pal.light, child: MaterialApp(home: Scaffold(body: Center(child: Text('низ'))))));
}

void push(WidgetTester tester, {Widget child = const Scaffold(body: Center(child: Text('верх')))}) =>
    navigatorOf(tester).push(QuietRoute<void>(builder: (_) => child));

void quiet(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  addTearDown(() => MotionPolicy.enabled = true);
}

Future<AppController> withDeadline() => makeController(group: 'ПИ-25а', subgroup: 1, stored: {
      'preferences': jsonEncode({'theme': 'light', 'onboarded': true}),
      'deadlines': jsonEncode([{'id': 'd', 'title': 'Лабораторная 4', 'due': '2026-10-28', 'createdAt': ''}, {'id': 'e', 'title': 'Реферат', 'due': '2026-10-29', 'createdAt': ''}]),
    });

void main() {
  setUpAll(loadFonts);

  test('длительности лежат в пределах 80–320 мс', () {
    for (final d in [Motion.press, Motion.release, Motion.fade, Motion.move, Motion.page]) {
      expect(d.inMilliseconds, inInclusiveRange(80, 320));
    }
  });

  testWidgets('страница проявляется с коротким сдвигом, нижняя стоит на месте', (tester) async {
    await openPlain(tester);
    push(tester);
    await tester.pump();
    await frames(tester, 4);
    final top = tester.getCenter(find.text('верх')).dx;
    final low = tester.getCenter(find.text('низ')).dx;
    expect(top, inExclusiveRange(400, 441));
    expect(low, 400);
    expect(await settleTime(tester), lessThan(400));
    expect(tester.getCenter(find.text('верх')).dx, 400);
  });

  testWidgets('возврат посреди открытия продолжает движение без скачка', (tester) async {
    await openPlain(tester);
    push(tester);
    await tester.pump();
    await frames(tester, 6);
    final before = tester.getCenter(find.text('верх')).dx;
    navigatorOf(tester).pop();
    await tester.pump();
    expect(tester.getCenter(find.text('верх')).dx, closeTo(before, 60));
    await settleTime(tester);
    expect(find.text('верх'), findsNothing);
    expect(tester.getCenter(find.text('низ')).dx, 400);
  });

  testWidgets('жест от края ведёт страницу за пальцем и отпускается обратно', (tester) async {
    await openPlain(tester);
    push(tester);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(5, 300));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    expect(tester.getCenter(find.text('верх')).dx, inInclusiveRange(480, 545));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('верх')).dx, 400);
    expect(navigatorOf(tester).userGestureInProgress, isFalse);
    await tester.flingFrom(const Offset(5, 300), const Offset(250, 0), 1600);
    await tester.pumpAndSettle();
    expect(find.text('верх'), findsNothing);
    expect(navigatorOf(tester).userGestureInProgress, isFalse);
  });

  testWidgets('системный жест назад Android ведёт страницу и завершается с того же места', (tester) async {
    Future<void> send(String method, [Object? arguments]) => tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/backgesture', const StandardMethodCodec().encodeMethodCall(MethodCall(method, arguments)), (_) {});
    Map<String, Object> event(double progress) => {'touchOffset': [5.0, 300.0], 'progress': progress, 'swipeEdge': 0};
    await openPlain(tester);
    push(tester);
    await tester.pumpAndSettle();
    await send('startBackGesture', event(0));
    await send('updateBackGestureProgress', event(0.3));
    await tester.pump();
    expect(tester.getCenter(find.text('верх')).dx, closeTo(400 + 240, 1));
    await send('cancelBackGesture');
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('верх')).dx, 400);
    await send('startBackGesture', event(0));
    await send('updateBackGestureProgress', event(0.4));
    await tester.pump();
    await send('commitBackGesture');
    await tester.pump();
    await tester.pump(_frame);
    expect(tester.getCenter(find.text('верх')).dx, greaterThan(700));
    await tester.pumpAndSettle();
    expect(find.text('верх'), findsNothing);
    expect(navigatorOf(tester).userGestureInProgress, isFalse);
  });

  testWidgets('страница с запретом выхода жестом не тянется', (tester) async {
    await openPlain(tester);
    push(tester, child: const PopScope(canPop: false, child: Scaffold(body: Center(child: Text('верх')))));
    await tester.pumpAndSettle();
    await tester.flingFrom(const Offset(5, 300), const Offset(300, 0), 1600);
    await tester.pumpAndSettle();
    expect(find.text('верх'), findsOneWidget);
    expect(tester.getCenter(find.text('верх')).dx, 400);
  });

  testWidgets('без анимаций страница открывается и закрывается сразу', (tester) async {
    await openPlain(tester, motion: false);
    push(tester);
    await tester.pump();
    await tester.pump();
    expect(tester.getCenter(find.text('верх')).dx, 400);
    expect(tester.hasRunningAnimations, isFalse);
    navigatorOf(tester).pop();
    await tester.pump();
    await tester.pump();
    expect(find.text('верх'), findsNothing);
  });

  Future<void> openSheet(WidgetTester tester, {bool motion = true, int rows = 30}) async {
    await openPlain(tester, motion: motion);
    showAppSheet<void>(tester.element(find.text('низ')), title: 'Лист', builder: (_) => Column(children: [for (var i = 0; i < rows; i++) SizedBox(height: 50, child: Text('строка $i'))]));
    await tester.pump();
  }

  testWidgets('лист ловится пальцем во время открытия и идёт с того же места', (tester) async {
    await openSheet(tester);
    await frames(tester, 7);
    final before = tester.getTopLeft(find.text('Лист')).dy;
    final gesture = await tester.startGesture(tester.getCenter(find.text('Лист')));
    await gesture.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Лист')).dy, closeTo(before, 70));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Лист'), findsOneWidget);
  });

  testWidgets('лист закрывается броском по содержимому и остаётся при коротком движении', (tester) async {
    await openSheet(tester);
    expect(await settleTime(tester), lessThan(400));
    final home = tester.getTopLeft(find.text('Лист')).dy;
    final gesture = await tester.startGesture(tester.getCenter(find.text('строка 2')));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Лист')).dy, greaterThan(home + 20));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Лист')).dy, home);
    await tester.fling(find.text('строка 2'), const Offset(0, 260), 2200);
    await tester.pumpAndSettle();
    expect(find.text('Лист'), findsNothing);
  });

  testWidgets('без анимаций лист появляется и уходит сразу', (tester) async {
    await openSheet(tester, motion: false, rows: 2);
    await tester.pump();
    final top = tester.getTopLeft(find.text('Лист')).dy;
    await frames(tester, 30);
    expect(tester.getTopLeft(find.text('Лист')).dy, top);
    navigatorOf(tester).pop();
    await tester.pump();
    await tester.pump();
    expect(find.text('Лист'), findsNothing);
  });

  testWidgets('быстрое касание всё равно видно, прокрутка нажатие снимает', (tester) async {
    var taps = 0;
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Center(child: Tap(onTap: () => taps++, child: const SizedBox(width: 100, height: 50)))));
    double shade() => tester.widget<FadeTransition>(find.descendant(of: find.byType(Tap), matching: find.byType(FadeTransition))).opacity.value;
    await tester.tap(find.byType(Tap));
    expect(taps, 1);
    await tester.pump();
    await frames(tester, 5);
    expect(shade(), lessThan(0.9));
    await tester.pumpAndSettle();
    expect(shade(), 1);
  });

  testWidgets('раскрытие меняет высоту плавно, прерывается и убирает содержимое', (tester) async {
    Future<void> show(bool open) => tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.topLeft, child: Reveal(open: open, child: const SizedBox(width: 50, height: 100, child: Text('ответ'))))));
    double height() => tester.getSize(find.byType(Reveal)).height;
    await show(false);
    expect(find.text('ответ'), findsNothing);
    await show(true);
    await tester.pump();
    await frames(tester, 2);
    final half = height();
    expect(half, inExclusiveRange(1, 99));
    await show(false);
    await tester.pump();
    expect(height(), closeTo(half, 40));
    await tester.pumpAndSettle();
    expect(find.text('ответ'), findsNothing);
    MotionPolicy.enabled = false;
    addTearDown(() => MotionPolicy.enabled = true);
    await show(true);
    expect(height(), 100);
  });

  testWidgets('данные после скелета не дают скачка высоты', (tester) async {
    Future<void> show(bool ready) => tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Align(alignment: Alignment.topLeft, child: Settle(ready: ready, child: SizedBox(width: 50, height: ready ? 300 : 100)))));
    double height() => tester.getSize(find.byType(Settle)).height;
    await show(false);
    await show(true);
    expect(height(), closeTo(100, 1));
    await tester.pumpAndSettle();
    expect(height(), 300);
  });

  testWidgets('число показывается сразу, меняется плавно и озвучивает итог', (tester) async {
    Future<void> show(int value) => tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: LiveNumber(value: value, format: (v) => '${v.round()} %', style: const TextStyle())));
    await show(10);
    expect(find.text('10 %'), findsOneWidget);
    await show(90);
    await tester.pump();
    await frames(tester, 3);
    expect(find.text('10 %'), findsNothing);
    expect(find.text('90 %'), findsNothing);
    expect(tester.widget<Text>(find.byType(Text)).semanticsLabel, '90 %');
    await tester.pumpAndSettle();
    expect(find.text('90 %'), findsOneWidget);
  });

  testWidgets('плашка дня идёт за пальцем и переходит на следующую неделю', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    double plate() => tester.getCenter(find.descendant(of: find.byType(WeekSlide).last, matching: find.byType(FractionallySizedBox))).dx;
    final start = plate();
    final gesture = await tester.startGesture(const Offset(300, 600));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.moveBy(const Offset(-150, 0));
    await tester.pump();
    final middle = plate();
    expect(middle, inExclusiveRange(start + 8, start + 50));
    await gesture.moveBy(const Offset(-120, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(plate(), greaterThan(middle));
    await tester.fling(find.byType(WeekSlide).last, const Offset(-200, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('31 октября'), findsOneWidget);
    expect(find.textContaining('Суббота'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('неделя и месяц листаются пальцем', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PeriodPager), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('26 окт – 1 ноя'), findsOneWidget);
    await tester.tap(find.text('Месяц'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PeriodPager), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Ноябрь 2026'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('пустая неделя весной называет причину', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    c.selectedDay.value = DateTime.utc(2027, 3, 10);
    await tester.tap(find.text('Неделя'));
    await tester.pumpAndSettle();
    expect(find.text('Расписание ещё не вышло'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('вкладки сменяются без пропажи содержимого и прерываются', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    c.tab.value = 2;
    await tester.pump();
    await frames(tester, 3);
    expect(find.text('Мои пропуски'), findsOneWidget);
    expect(find.text('Пятница · нижняя неделя'), findsOneWidget);
    c.tab.value = 3;
    await tester.pump();
    c.tab.value = 1;
    await tester.pumpAndSettle();
    expect(find.text('Пятница · нижняя неделя'), findsOneWidget);
    expect(find.text('Оформление'), findsNothing);
    await unmount(tester);
  });

  testWidgets('дедлайн сохраняется сразу, строка уходит после галочки, повторное касание возвращает', (tester) async {
    final c = await withDeadline();
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pumpAndSettle();
    final box = find.descendant(of: find.widgetWithText(DeadlineRow, 'Лабораторная 4'), matching: find.byType(CheckDraw));
    await tester.ensureVisible(box);
    await tester.pumpAndSettle();
    await tester.tap(box);
    expect(c.store.deadlines.value.firstWhere((d) => d.id == 'd').done, isTrue);
    await tester.pump();
    await frames(tester, 6);
    expect(find.text('Лабораторная 4'), findsOneWidget);
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(c.store.deadlines.value.firstWhere((d) => d.id == 'd').done, isFalse);
    expect(find.text('Лабораторная 4'), findsOneWidget);
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(find.text('Лабораторная 4'), findsNothing);
    expect(settlingDeadlines.contains('d'), isFalse);
    await unmount(tester);
  });

  testWidgets('уход со страницы посреди галочки ничего не оставляет', (tester) async {
    final c = await withDeadline();
    await pumpApp(tester, c);
    navigatorOf(tester).pushNamed('/deadlines');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.widgetWithText(DeadlineRow, 'Лабораторная 4'), matching: find.byType(CheckDraw)));
    await tester.pump(_frame);
    await unmount(tester);
    await tester.pump();
    expect(settlingDeadlines.contains('d'), isFalse);
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('анимации отключены: вкладка, день, галочка меняются одним кадром', (tester) async {
    quiet(tester);
    final c = await withDeadline();
    await pumpApp(tester, c);
    c.selectedDay.value = DateTime.utc(2026, 10, 25);
    await tester.pump();
    c.tab.value = 0;
    await tester.pump();
    expect(find.text('Пятница · нижняя неделя'), findsNothing);
    await tester.ensureVisible(find.text('Лабораторная 4'));
    await tester.pump();
    await tester.tap(find.descendant(of: find.widgetWithText(DeadlineRow, 'Лабораторная 4'), matching: find.byType(CheckDraw)));
    await tester.pump();
    expect(find.text('Лабораторная 4'), findsNothing);
    await unmount(tester);
  });

  testWidgets('снятие экрана посреди движения не оставляет живых анимаций', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pump(_frame);
    c.selectedDay.value = DateTime.utc(2026, 11, 20);
    navigatorOf(tester).pushNamed('/deadlines?new=1');
    await tester.pump(_frame);
    await frames(tester, 2);
    await unmount(tester);
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

}
