import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/domain/campus.dart';
import 'package:flutter_lab/domain/campus_map.dart';
import 'package:flutter_lab/domain/campus_places.dart';
import 'package:flutter_lab/domain/campus_plans.dart';
import 'package:flutter_lab/domain/campus_walk.dart';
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
        if (a != b) expect(routeShape(a, b).points.length, greaterThan(1), reason: '$a → $b');
      }
    }
  });

  test('маршруты обходят здания и не проходят через закрытые ворота', () {
    final walls = [for (final b in campusBlocks) (boundsOf(b.ring), b)];
    for (final a in campusShapes.keys) {
      for (final b in campusShapes.keys) {
        if (a == b) continue;
        for (final side in [null, ...RouteSide.values]) {
          final route = routeShape(a, b, side);
          for (var i = 0; i + 1 < route.points.length; i++) {
            if (route.inside.contains(i)) continue;
            final p = route.points[i], q = route.points[i + 1];
            final count = max(1, (q - p).distance.ceil());
            for (var k = 0; k <= count; k++) {
              final at = Offset.lerp(p, q, k / count)!;
              if (campusDoors.any((d) => (d - at).distance < 3)) continue;
              for (final (box, block) in walls) {
                if (!box.contains(at)) continue;
                expect(inside(at, block.ring), isFalse, reason: '$a → $b $side: $at в здании ${block.id} ${block.center}');
              }
              expect(campusGates.any((g) => (g - at).distance < 2), isFalse, reason: '$a → $b $at');
            }
          }
        }
      }
    }
  });

  test('шаги маршрута складываются в его длину и не повторяют ориентир', () {
    for (final a in campusShapes.keys) {
      for (final b in campusShapes.keys) {
        if (a == b) continue;
        final route = routeShape(a, b);
        final steps = walkSteps(route, a, b);
        expect(steps.length, inInclusiveRange(1, 10), reason: '$a → $b ${steps.map((s) => s.title)}');
        expect(steps.fold(0, (n, s) => n + s.meters), closeTo(route.meters, route.meters * 0.14 + 8), reason: '$a → $b');
        expect(steps.any((s) => s.detail == 'Мимо корпуса $a' || s.detail == 'Мимо корпуса $b'), isFalse);
      }
    }
    expect(alongStreet('проспект Садовый'), 'по Садовому проспекту');
    expect(alongStreet('улица Красноармейская'), 'по Красноармейской улице');
    expect(alongStreet('улица Артёма'), 'по улице Артёма');
    expect(alongStreet('бульвар Пушкина'), 'по бульвару Пушкина');
  });

  test('двор и улица отличаются входами', () {
    final sides = routeSides('1', '2');
    expect(sides[RouteSide.street]!.meters, lessThan(sides[RouteSide.yard]!.meters));
    expect(sides[RouteSide.yard]!.doors, ('e1', 'e2'));
    expect(routeSides('4', '5'), isEmpty);
    expect(routeSides(null, '5'), isEmpty);
  });

  testWidgets('показ пути ведёт камеру и останавливается', (tester) async {
    await start(tester);
    await open(tester, '/campus?from=8&to=9');
    final camera = tester.widget<CampusMap>(find.byType(CampusMap)).camera;
    final before = camera.center;
    await photo(tester, 'before');
    await tester.tap(find.bySemanticsLabel('Показать путь'));
    await settle(tester);
    await settle(tester);
    expect((camera.center - before).distance, greaterThan(5));
    await photo(tester, 'tour');
    await tester.tap(find.bySemanticsLabel('Остановить показ'));
    await settle(tester);
    expect(find.bySemanticsLabel('Показать путь'), findsOneWidget);
    await tester.tap(find.textContaining('Улицей'));
    await settle(tester);
    await photo(tester, 'street');
    await tester.drag(find.textContaining('Выйти '), const Offset(0, -300));
    await settle(tester);
    await tester.tap(find.textContaining('Артёма').first);
    await settle(tester);
    await photo(tester, 'leg');
    expect(tester.takeException(), isNull);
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
    expect(find.text('Выйти во двор'), findsOneWidget);
    final sheet = find.ancestor(of: find.text('Выйти во двор'), matching: find.byType(ListView));
    for (var i = 0; i < 12 && find.text('Подняться на 2 этаж, 1.213').evaluate().isEmpty; i++) {
      await tester.drag(sheet, const Offset(0, -360));
      await settle(tester);
    }
    expect(find.text('Подняться на 2 этаж, 1.213'), findsOneWidget);
    await tester.drag(find.text('Подняться на 2 этаж, 1.213'), const Offset(0, 900));
    await settle(tester);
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

  test('контуры разбиваются на треугольники той же площади', () {
    double area(Offset a, Offset b, Offset c) => ((b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx)).abs() / 2;
    for (final b in campusBlocks) {
      var whole = 0.0, parts = 0.0;
      for (var i = 0; i < b.ring.length; i++) {
        final p = b.ring[i], q = b.ring[(i + 1) % b.ring.length];
        whole += (p.dx * q.dy - q.dx * p.dy) / 2;
      }
      for (var i = 0; i < b.faces.length; i += 3) {
        parts += area(b.ring[b.faces[i]], b.ring[b.faces[i + 1]], b.ring[b.faces[i + 2]]);
      }
      expect(parts, closeTo(whole, whole * 0.02 + 0.5), reason: '${b.id} ${b.center}');
    }
  });

  test('наклон и поворот обратимы на любом этаже', () {
    final view = Projection(0.7, 0.9);
    for (final z in [0.0, 13.2, 30.0]) {
      expect((view.world(view.flat(const Offset(210, 1900), z), z) - const Offset(210, 1900)).distance, lessThan(1e-6));
    }
  });

  test('этажей не меньше, чем говорят номера кабинетов', () {
    expect(campusFloors, {'1': 4, '2': 3, '4': 4, '5': 4, '8': 8, '9': 6, '11': 5});
  });

  test('нажатие на крышу и на стену попадает в корпус', () {
    final view = Projection(mapTurn, mapLean);
    for (final e in campusCenters.entries) {
      expect(buildingUnder(view.flat(e.value, heightOf(e.key)), view), e.key);
    }
  });

  test('отметки кабинетов переживают отправку, чужие точки отброшены', () {
    final at = campusCenters['8']!;
    final sent = parsePins(pinsText({'8.605': at}));
    expect(sent.keys, ['8.605']);
    expect((sent['8.605']! - at).distance, lessThan(0.2));
    expect(parsePins('8.605 1 1\nпривет 8.605 10 10\n77.100 300 300'), isEmpty);
    final notes = CampusNotes.fromJson(jsonDecode(jsonEncode(const CampusNotes().withPins(sent).toJson())) as Map<String, dynamic>);
    expect(notes.pinsOf('8', 6), sent);
    expect(notes.pinsOf('8', 5), isEmpty);
    expect(notes.withPrice('Борщ', 90).pins, sent);
    expect(notes.withPin('8.605', null).pins, isEmpty);
  });

  test('время на лестницы растёт с этажом', () {
    expect(stairsTime(null, null), 0);
    expect(stairsTime(1, 0), 0);
    expect(stairsTime(6, 3), 3);
  });

  test('планы этажей ложатся на контур корпуса', () {
    for (final (building, floor, count, named) in [('1', 1, 48, 2), ('1', 3, 50, 2), ('1', 4, 25, 1), ('2', 2, 25, 3), ('2', 3, 25, 2)]) {
      final plan = planOf(building, floor)!;
      final box = boundsOf(campusShapes[building]!).inflate(1);
      expect(plan.rooms.length, greaterThanOrEqualTo(count - 8), reason: '$building.$floor');
      expect(plan.named.length, named);
      for (final r in plan.rooms) {
        expect(box.contains(r.area.topLeft) && box.contains(r.area.bottomRight - const Offset(0.01, 0.01)), isTrue, reason: '$building.$floor ${r.area}');
        expect(inside(r.area.center, plan.outline.ring), isTrue, reason: '$building.$floor ${r.area}');
        for (final other in plan.rooms) {
          if (identical(r, other)) continue;
          final common = r.area.intersect(other.area);
          expect(common.width > 0.35 && common.height > 0.35, isFalse, reason: '$building.$floor ${r.area} ${other.area}');
        }
      }
      for (final e in plan.named.entries) {
        expect(floorOf(e.key), floor);
        expect(plan.roomAt(e.value)!.room, e.key);
      }
    }
    expect(planOf('8', 1), isNull);
  });

  testWidgets('кабинет отмечается на срезе этажа и находится нажатием', (tester) async {
    final c = await start(tester);
    await open(tester, '/campus?building=8.605');
    await settle(tester);
    await tester.tap(find.text('Отметить 8.605 на карте'));
    await settle(tester);
    expect(find.text('Нажмите, где находится 8.605'), findsOneWidget);
    MapCamera camera() => tester.widget<CampusMap>(find.byType(CampusMap)).camera;
    final at = camera().toScreen(campusCenters['8']!, floorBase(6));
    await tester.tapAt(at);
    await settle(tester);
    expect((c.store.campus.value.pins['8.605']! - campusCenters['8']!).distance, lessThan(1));
    await photo(tester, 'pin');
    await tester.tap(find.bySemanticsLabel('Закрыть'));
    await settle(tester);
    expect(find.text('Корпуса'), findsOneWidget);
  });

  testWidgets('карта поворачивается, а сборка объёма укладывается в кадр', (tester) async {
    await start(tester);
    await open(tester, '/campus');
    final camera = tester.widget<CampusMap>(find.byType(CampusMap)).camera;
    expect(camera.pitch, closeTo(mapLean, 0.01));
    await tester.tap(find.bySemanticsLabel('Повернуть на север'));
    await settle(tester);
    expect(camera.bearing, closeTo(0, 0.001));
    await tester.tap(find.bySemanticsLabel('Плоская карта'));
    await settle(tester);
    expect(camera.pitch, 0);
    await photo(tester, 'flat');
    final paint = tester.renderObject<RenderCustomPaint>(find.descendant(of: find.byType(CampusMap), matching: find.byType(CustomPaint)).first);
    final watch = Stopwatch();
    for (var i = 0; i < 120; i++) {
      if (i == 20) watch.start();
      camera.set(camera.center, camera.scale, bearing: i * 0.05, pitch: 0.9);
      final recorder = ui.PictureRecorder();
      paint.painter!.paint(Canvas(recorder), paint.size);
      recorder.endRecording().dispose();
    }
    final frame = watch.elapsedMicroseconds / 100;
    debugPrint('поворот карты: ${frame.toStringAsFixed(0)} мкс');
    expect(frame, lessThan(12000));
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
        ('floor', '/campus?building=8.605'),
        ('plan1', '/campus?building=1.113'),
        ('plan3', '/campus?building=1.317'),
        ('plan4', '/campus?building=1.408'),
        ('plan22', '/campus?building=2.233'),
        ('plan23', '/campus?building=2.335'),
      ]) {
        await open(tester, path);
        await photo(tester, '$mode-$name');
        tester.state<NavigatorState>(find.byType(Navigator).first).popUntil((r) => r.isFirst);
        await settle(tester);
      }
      await open(tester, '/campus');
      await tester.drag(find.text('Переходы сегодня'), const Offset(0, -420));
      await settle(tester);
      await photo(tester, '$mode-sheet');
      await tester.enterText(find.byType(TextField), 'инженерия');
      await settle(tester);
      await photo(tester, '$mode-search');
      expect(tester.takeException(), isNull);
    });
  }
}
