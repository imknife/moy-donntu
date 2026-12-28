import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/domain/campus.dart';
import 'package:flutter_lab/domain/campus_map.dart';
import 'package:flutter_lab/domain/campus_places.dart';
import 'package:flutter_lab/ui/campus_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final screen = GlobalKey();

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> open(WidgetTester tester, String page) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(page);
  await settle(tester);
}

void main() {
  setUpAll(loadFonts);

  Future<AppController> start(WidgetTester tester, {Map<String, Object> prefs = const {}, Size size = const Size(420, 900), DateTime? now}) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: now ?? DateTime.utc(2026, 10, 23, 5), stored: {
      'preferences': jsonEncode({'onboarded': true, ...prefs}),
    });
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(RepaintBoundary(key: screen, child: App(controller: c)));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return c;
  }

  Future<void> photo(WidgetTester tester, String name) async {
    final dir = Platform.environment['SHOT_DIR'];
    if (dir == null) return;
    await tester.runAsync(() async {
      final image = await (screen.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  test('у каждого корпуса с координатами есть контур, и входы лежат рядом с ним', () {
    for (final b in campusBuildings.where((b) => b.rooms)) {
      final shape = campusShapes[b.id]!;
      expect(inside(campusCenters[b.id]!, shape), isTrue, reason: b.id);
      for (final node in campusEntrances(b.id)) {
        final door = toMeters(campusPathNodes[node]!);
        expect(boundsOf(shape).inflate(25).contains(door), isTrue, reason: '${b.id} $node $door ${boundsOf(shape)}');
      }
    }
  });

  test('нажатие попадает в корпус', () {
    for (final e in campusCenters.entries) {
      expect(buildingAt(e.value), e.key);
    }
    expect(buildingAt(const Offset(-500, -500), reach: 30), isNull);
  });

  test('маршруты есть между всеми корпусами на карте', () {
    for (final a in campusShapes.keys) {
      for (final b in campusShapes.keys) {
        if (a != b) expect(routeLine(a, b).length, greaterThan(1), reason: '$a → $b');
      }
    }
  });

  test('этаж показан только там, где он известен', () {
    expect(floorOf('9.404'), 4);
    expect(floorOf('8.605'), 6);
    expect(floorOf('4.001'), 1);
    expect(floorOf('4.027'), 3);
    expect(floorOf('4.033'), isNull);
    expect(floorOf('11.247а'), 2);
  });

  test('поиск находит кабинет, кафедру, деканат и столовую', () {
    expect(searchPlaces('8.605').first.title, '8.605');
    expect(searchPlaces('ауд 605').any((h) => h.title == '8.605'), isTrue);
    expect(searchPlaces('кафедра программная инженерия').first.spot.building, '5');
    expect(searchPlaces('деканат фисп').first.spot.room, '4.027');
    expect(searchPlaces('столовая').first.spot.building, '8');
    expect(searchPlaces('бухгалтерия').first.spot.room, '2.141');
    expect(searchPlaces('корпус 6').first.spot, const Spot('6'));
    expect(searchPlaces('абракадабра'), isEmpty);
  });

  test('цена пиццы 100, остальные появляются после ввода', () {
    const notes = CampusNotes();
    expect(notes.price('Пицца'), 100);
    expect(notes.price('Борщ'), isNull);
    final next = CampusNotes.fromJson(jsonDecode(jsonEncode(notes.withPrice('Борщ', 90).withPlan('8/3', 'a.jpg').toJson())) as Map<String, dynamic>);
    expect(next.price('Борщ'), 90);
    expect(next.plans['8/3'], 'a.jpg');
    expect(next.withPrice('Борщ', null).price('Борщ'), isNull);
  });

  test('сдвиг карты ограничен, а приближение держит точку под пальцем', () {
    final camera = MapCamera()..view = const Size(400, 800);
    camera.set(const Offset(200, 1900), 1);
    final world = camera.toWorld(const Offset(100, 300));
    camera.zoomAt(const Offset(100, 300), 2);
    expect((camera.toWorld(const Offset(100, 300)) - world).distance, lessThan(0.01));
    camera.set(const Offset(9999, 9999), 99);
    expect(camera.scale, lessThan(10));
    expect(camera.center.dy, lessThan(2600));
  });

  testWidgets('из поиска кабинета строится маршрут', (tester) async {
    await start(tester);
    await open(tester, '/campus?from=4');
    await tester.tap(find.text('Куда'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '1.213');
    await settle(tester);
    await tester.tap(find.textContaining('Большой актовый зал'));
    await settle(tester);
    expect(find.text('Выйти из корпуса 4'), findsOneWidget);
    expect(find.text('Подняться на 2 этаж, 1.213'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Убрать маршрут'));
    await settle(tester);
    expect(find.text('Корпуса'), findsOneWidget);
  });

  testWidgets('карта двигается и приближается без перестройки страницы', (tester) async {
    await start(tester);
    await open(tester, '/campus');
    final map = tester.widget<CampusMap>(find.byType(CampusMap));
    final before = map.camera.center;
    await tester.dragFrom(const Offset(200, 260), const Offset(60, -80));
    await settle(tester);
    expect(map.camera.center, isNot(before));
    expect(identical(map, tester.widget<CampusMap>(find.byType(CampusMap))), isTrue);
    final scale = map.camera.scale;
    await tester.tap(find.bySemanticsLabel('Приблизить'));
    await settle(tester);
    expect(map.camera.scale, greaterThan(scale));
  });

  testWidgets('перерисовка карты укладывается в кадр', (tester) async {
    await start(tester);
    await open(tester, '/campus?from=8&to=1');
    final paint = tester.renderObject<RenderCustomPaint>(find.descendant(of: find.byType(CampusMap), matching: find.byType(CustomPaint)).first);
    final camera = tester.widget<CampusMap>(find.byType(CampusMap)).camera;
    final watch = Stopwatch();
    for (var i = 0; i < 220; i++) {
      if (i == 20) watch.start();
      camera.set(Offset(200 + i % 40, 1900 + i % 60), 0.8 + i % 9 * 0.4);
      final recorder = ui.PictureRecorder();
      paint.painter!.paint(Canvas(recorder), paint.size);
      recorder.endRecording().dispose();
    }
    final frame = watch.elapsedMicroseconds / 200;
    debugPrint('кадр карты: ${frame.toStringAsFixed(0)} мкс');
    expect(frame, lessThan(4000));
  });

  testWidgets('общий поиск находит кафедру и открывает её на карте', (tester) async {
    await start(tester);
    await open(tester, '/search');
    await tester.enterText(find.byType(TextField), 'программная инженерия');
    await settle(tester);
    await tester.tap(find.text('Кафедра «Программная инженерия»'));
    await settle(tester);
    expect(find.text('5.425'), findsOneWidget);
    expect(find.text('Маршрут'), findsOneWidget);
  });

  testWidgets('цена блюда сохраняется', (tester) async {
    final c = await start(tester);
    await open(tester, '/food');
    expect(find.text('100\u00a0₽', skipOffstage: false), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Борщ'), 200, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Борщ'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '95');
    await tester.tap(find.text('Сохранить'));
    await settle(tester);
    expect(c.store.campus.value.price('Борщ'), 95);
    expect(find.text('95\u00a0₽'), findsOneWidget);
  });

  for (final (mode, prefs, size) in [
    ('light', <String, Object>{'theme': 'light'}, const Size(420, 900)),
    ('dark', <String, Object>{'theme': 'dark'}, const Size(420, 900)),
    ('small', <String, Object>{'theme': 'light'}, const Size(320, 640)),
  ]) {
    testWidgets('страницы кампуса: $mode', (tester) async {
      await start(tester, prefs: prefs, size: size);
      for (final (name, path) in [
        ('home', '/campus'),
        ('route', '/campus?from=8.605&to=4.027'),
        ('far', '/campus?from=8&to=11.516'),
        ('place', '/campus?building=8'),
        ('building', '/building?id=8'),
        ('fourth', '/building?id=4'),
        ('room', '/room?room=8.605'),
        ('food', '/food'),
      ]) {
        await open(tester, path);
        await photo(tester, '$mode-$name');
        tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
        await settle(tester);
      }
      await open(tester, '/campus');
      await tester.enterText(find.byType(TextField), 'инженерия');
      await settle(tester);
      await photo(tester, '$mode-search');
      expect(tester.takeException(), isNull);
    });
  }
}
