import 'package:flutter/material.dart';
import 'package:flutter_lab/domain/season.dart';
import 'package:flutter_lab/domain/time_utils.dart';
import 'package:flutter_lab/ui/pet.dart';
import 'package:flutter_lab/ui/season_sky.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage5_test.dart' show go;
import 'support.dart';

void main() {
  setUpAll(loadFonts);

  test('сезон меняется сам по дате', () {
    expect(seasonOn(DateTime.utc(2026, 12, 14)), Season.none);
    expect(seasonOn(DateTime.utc(2026, 12, 15)), Season.newYear);
    expect(seasonOn(DateTime.utc(2027, 1, 14)), Season.newYear);
    expect(seasonOn(DateTime.utc(2027, 1, 15)), Season.winter);
    expect(seasonOn(DateTime.utc(2028, 2, 29)), Season.winter);
    expect(seasonOn(DateTime.utc(2027, 3, 1)), Season.spring);
    expect(seasonOn(DateTime.utc(2027, 6, 1)), Season.none);
    expect(seasonStatus(DateTime.utc(2026, 12, 28)), 'Новый год до 14 января');
    for (var day = DateTime.utc(2026, 12, 1); day.isBefore(DateTime.utc(2028, 1, 1)); day = addDays(day, 1)) {
      expect(seasonOn(seasonLastDay(day)), seasonOn(day), reason: ymd(day));
    }
  });

  test('подарок один в день, без повторов и с сохранением', () {
    var log = const SeasonLog();
    final today = DateTime.utc(2026, 12, 28);
    log = log.open(today);
    expect(log.items, hasLength(1));
    expect(identical(log.open(today), log), isTrue);
    expect(log.giftWaits(DateTime.utc(2026, 12, 27)), isFalse);
    for (var i = 1; i <= 17; i++) {
      log = log.open(addDays(today, i));
    }
    expect(log.items.toSet(), hasLength(log.items.length));
    expect(log.openedIn(Season.newYear), 18);
    final back = SeasonLog.fromJson(log.toJson());
    expect(back.toJson(), log.toJson());
    expect(SeasonLog.fromJson(const {'items': 5}).items, isEmpty);
    expect(seasonGifts.map((g) => g.id).toSet(), hasLength(seasonGifts.length));
  });

  testWidgets('питомец и подарок видны, выключаются в «Оформлении»', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 28, 7));
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pumpAndSettle();
    expect(find.byType(SeasonPet), findsOneWidget);
    expect(find.byType(SeasonSky), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Подарок дня'));
    await tester.pumpAndSettle();
    expect(c.store.season.value.items, hasLength(1));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    c.store.setPrefs((p) => p.copyWith(seasonal: false, pet: false));
    await tester.pumpAndSettle();
    expect(find.byType(SeasonPet), findsNothing);
    expect(find.byType(SeasonSky), findsNothing);
    expect(find.bySemanticsLabel('Подарок дня'), findsNothing);
    await unmount(tester);
  });

  testWidgets('небо сезона есть на всех вкладках, полоса батареи в расписании закрыта', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 28, 8));
    tester.view.padding = FakeViewPadding(top: 34 * tester.view.devicePixelRatio);
    addTearDown(tester.view.resetPadding);
    await pumpApp(tester, c);
    for (final tab in [0, 1, 2, 3]) {
      c.tab.value = tab;
      await tester.pumpAndSettle();
      expect(find.byType(SeasonSky), findsWidgets, reason: '$tab');
    }
    c.tab.value = 1;
    await tester.pumpAndSettle();
    final veil = find.byKey(const ValueKey('status-veil'));
    expect(tester.getRect(veil), Rect.fromLTWH(0, 0, tester.getSize(find.byType(Navigator).first).width, 34));
    expect(tester.widget<ColoredBox>(veil).color.a, 1);
    await unmount(tester);
  });

  testWidgets('на подготовке, таймере и пробном экзамене оформления нет', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2027, 1, 13, 7));
    await pumpApp(tester, c);
    for (final page in ['exam', 'focus', 'mock']) {
      await go(tester, '/$page?subject=${Uri.encodeQueryComponent('Дискретная математика')}');
      expect(find.byType(SeasonPet), findsNothing);
      expect(find.byType(SeasonSky), findsNothing);
    }
    await unmount(tester);
  });
}
