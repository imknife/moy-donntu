import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_lab/data/schedule_model.dart';
import 'package:flutter_lab/data/store.dart';
import 'package:flutter_lab/data/teacher_package.dart';
import 'package:flutter_lab/data/updater.dart';
import 'package:flutter_lab/data/widget_sync.dart';
import 'package:flutter_lab/domain/directory.dart';
import 'package:flutter_lab/ui/appearance.dart';
import 'package:flutter_lab/ui/common.dart';
import 'package:flutter_lab/ui/notices_page.dart';
import 'package:flutter_lab/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<void> go(WidgetTester tester, String location) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(location);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  test('оформление переживает сохранение настроек', () {
    final prefs = const Prefs().copyWith(accent: 0xFF00897B, accent2: 0xFF7E57C2, twoAccents: false, kindColors: {'lab': 0xFFE53935}, iconTone: 'custom', iconColor: 0xFFF57C00, roundCorners: true);
    final back = Prefs.fromJson(jsonDecode(jsonEncode(prefs.toJson())) as Map<String, dynamic>);
    expect(back.accent, 0xFF00897B);
    expect(back.accent2, 0xFF7E57C2);
    expect(back.twoAccents, isFalse);
    expect(back.kindColors, {'lab': 0xFFE53935});
    expect(back.iconTone, 'custom');
    expect(back.iconColor, 0xFFF57C00);
    expect(back.roundCorners, isTrue);
    final empty = Prefs.fromJson(const {});
    expect(empty.accent, 0);
    expect(empty.twoAccents, isTrue);
    expect(empty.roundCorners, isFalse);
  });

  test('любой выбранный акцент читается в обеих темах', () {
    final seeds = [...accentPresets, 0xFFFFEB3B, 0xFF000000, 0xFFFFFFFF, 0xFF121212];
    for (final base in [Pal.light, Pal.darkPal]) {
      for (final seed in seeds) {
        final pal = resolvePal(base, const Prefs().copyWith(accent: seed));
        expect(contrastRatio(pal.link, base.surface), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)} ссылка');
        expect(contrastRatio(pal.link, pal.tint), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)} ссылка на выбранном');
        expect(contrastRatio(pal.onLink, pal.link), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)} текст на кнопке');
        final second = resolvePal(base, const Prefs().copyWith(accent2: seed));
        expect(contrastRatio(second.segmentOnText, second.segmentOn), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)} сегмент');
      }
    }
  });

  test('цвета занятий и иконок подменяются, без настроек палитра прежняя', () {
    for (final base in [Pal.light, Pal.darkPal]) {
      final plain = resolvePal(base, const Prefs());
      expect(plain.link, base.link);
      expect(plain.tint, base.tint);
      expect(plain.onLink, base.onLink);
      expect(plain.segmentOn, base.segmentOn);
      expect(plain.segmentOnText, base.segmentOnText);
      expect(plain.kindColors, isEmpty);
      expect(plain.iconTone, isNull);
      expect(plain.corner, softCorner);
    }
    final custom = resolvePal(Pal.light, const Prefs().copyWith(kindColors: {'lab': 0xFFE53935}, iconTone: 'accent'));
    expect(custom.kindTone('lab')!.$1.toARGB32(), isNot(Pal.light.kindTone('lab')!.$1.toARGB32()));
    expect(custom.kindTone('lecture'), Pal.light.kindTone('lecture'));
    expect(custom.iconTone, custom.link);
    expect(contrastRatio(custom.kindTone('lab')!.$1, Pal.light.surface), greaterThanOrEqualTo(3));
  });

  test('выбранный день: мягкий — оттенок акцента, яркий — сам акцент', () {
    final seeds = [0, ...accentPresets, 0xFFFFEB3B, 0xFF000000, 0xFFFFFFFF];
    for (final base in [Pal.light, Pal.darkPal]) {
      for (final seed in seeds) {
        final soft = resolvePal(base, const Prefs().copyWith(accent: seed));
        expect(soft.daySolid, isFalse);
        expect(soft.dayOn, soft.tint);
        expect(soft.dayOnText, soft.link);
        expect(contrastRatio(soft.dayOnText, soft.dayOn), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)}');
        final solid = resolvePal(base, const Prefs().copyWith(accent: seed, daySolid: true));
        expect(solid.dayOn, solid.link);
        expect(solid.dayOnText, solid.onLink);
        expect(contrastRatio(solid.dayOnText, solid.dayOn), greaterThanOrEqualTo(4.5), reason: '${base.dark} ${seed.toRadixString(16)}');
      }
    }
  });

  test('на экран блокировки для преподавателя уходит его расписание с группами', () async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    final monday = DateTime.utc(2026, 10, 26);
    final pkg = teacherPackage(
      'Иванова Е. С.',
      [SharedLesson(day: 1, num: 2, week: 'BOTH', subgroup: 0, subject: 'Математический анализ', kind: 'lecture', rooms: ['8.705'], teachers: ['Иванова Е. С.'], groups: ['ПИ-25а', 'ПИ-25б'])],
      null,
    );
    final model = ScheduleModel(pkg: pkg, subgroup: 0, names: c.names, nowInstant: c.clock.now());
    final prefs = c.store.prefs.value;
    final snapshot = widgetSnapshot(model, c.names, monday, prefs, c.store.selection.value, 1, teacher: 'Иванова Е. С.');
    expect(snapshot['group'], 'Иванова Е. С.');
    expect(snapshot['groupCode'], '');
    expect(snapshot['changeAlerts'], isFalse);
    final lessons = ((snapshot['days'] as List).first as Map)['lessons'] as List;
    expect((lessons.single as Map)['teacher'], 'ПИ-25а, ПИ-25б');
    final forGroup = widgetSnapshot(c.model.value, c.names, monday, prefs, c.store.selection.value, 1);
    expect(forGroup['groupCode'], 'ПИ-25а');
    expect(widgetSnapshot(null, c.names, monday, prefs, c.store.selection.value, 1, teacher: 'Иванова Е. С.')['group'], 'Иванова Е. С.');
  });

  testWidgets('выбор преподавателя строит его модель в контроллере', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    expect(c.teacherModel.value, isNull);
    c.store.setPrefs((p) => p.copyWith(activeTeacher: 'Агарков А.В.'));
    for (var i = 0; i < 30 && c.teacherModel.value == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(c.teacherModel.value, isNotNull);
    expect(c.teacherModel.value!.pkg.code, 'Агарков А.В.');
    c.store.setPrefs((p) => p.copyWith(activeTeacher: ''));
    await tester.pumpAndSettle();
    expect(c.teacherModel.value, isNull);
    await unmount(tester);
  });

  testWidgets('«Мои расписания»: сохранённые, вкладка преподавателей и звёздочка', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, stored: {
      'preferences': jsonEncode({'savedTeachers': ['Боднар А.В.'], 'savedGroups': ['ПИ-25б']}),
    });
    await pumpApp(tester, c);
    await go(tester, '/groups');
    expect(find.text('Вся группа'), findsOneWidget);
    expect(find.text('СОХРАНЁННЫЕ'), findsOneWidget);
    expect(find.text('Боднар Алина Валериевна'), findsOneWidget);
    await tester.ensureVisible(find.text('Преподаватели'));
    await tester.tap(find.text('Преподаватели'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'боднар');
    await pumpUntilFound(tester, find.descendant(of: find.byType(LimitedRows), matching: find.text('Боднар Алина Валериевна')));
    await tester.ensureVisible(find.text('Боднар Алина Валериевна').last);
    await tester.tap(find.text('Боднар Алина Валериевна').last);
    await pumpUntilFound(tester, find.text('Сделать моим'));
    await tester.tap(find.text('Сделать моим'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.activeTeacher, 'Боднар А.В.');
    await unmount(tester);
  });

  testWidgets('аудитория: тап мимо снимает выделение пары', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/room?room=8.705&date=2026-10-23');
    await pumpUntilFound(tester, find.textContaining('Корпус 8'));
    bool picked() => find.byWidgetPredicate((w) {
          if (w is! Container) return false;
          final decoration = w.decoration;
          return decoration is BoxDecoration && decoration.border is Border && (decoration.border! as Border).top.width == 2;
        }).evaluate().isNotEmpty;
    final blocks = find.bySemanticsLabel(RegExp('^Занято '));
    expect(blocks, findsWidgets);
    expect(picked(), isFalse);
    await tester.tap(blocks.first);
    await tester.pumpAndSettle();
    expect(picked(), isTrue);
    await tester.tapAt(const Offset(210, 860));
    await tester.pumpAndSettle();
    expect(picked(), isFalse);
    await unmount(tester);
  });

  testWidgets('свободные аудитории: переключатель «Занятые» и «Все»', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/rooms');
    await pumpUntilFound(tester, find.textContaining('Корпус 4'));
    expect(find.text('СВОБОДНО СЕЙЧАС'), findsOneWidget);
    await tester.tap(find.text('Занятые'));
    await pumpUntilFound(tester, find.text('ЗАНЯТО СЕЙЧАС'));
    expect(find.text('ЗАНЯТО СЕЙЧАС'), findsOneWidget);
    await pumpUntilFound(tester, find.bySemanticsLabel(RegExp('^Аудитория ')));
    expect(find.bySemanticsLabel(RegExp('^Аудитория ')), findsWidgets);
    expect(find.textContaining(RegExp('занята', caseSensitive: false)), findsNothing);
    await tester.tap(find.text('Все'));
    await pumpUntilFound(tester, find.textContaining('ВСЕ АУДИТОРИИ'));
    expect(find.textContaining('ВСЕ АУДИТОРИИ'), findsOneWidget);
    expect(find.textContaining(RegExp('занята', caseSensitive: false)), findsWidgets);
    await unmount(tester);
  });

  test('скругления: обычное 22, круглое больше, мелкие и карточки не вырастают сверх меры', () {
    expect(resolvePal(Pal.light, const Prefs().copyWith(roundCorners: true)).corner, roundCorner);
    expect(resolvePal(Pal.light, const Prefs()).corner, softCorner);
    addTearDown(() => Corners.scale = 1);
    Corners.scale = softCorner;
    expect(16 * Corners.scale, 22);
    Corners.scale = roundCorner;
    expect(rounded(2).topLeft.x, 2);
    expect(rounded(28).topLeft.x, 40);
  });

  testWidgets('оформление: тема, скругление, акцент и сброс', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/appearance');
    expect(c.store.prefs.value.theme, ThemeChoice.system);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.theme, ThemeChoice.light);
    await tester.tap(find.text('Светлая'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Тема Тёмная'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.theme, ThemeChoice.dark);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Дополнительные настройки'));
    await tester.tap(find.text('Дополнительные настройки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Круглые'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.roundCorners, isTrue);
    expect(Corners.scale, roundCorner);
    expect(c.store.prefs.value.daySolid, isFalse);
    await tester.ensureVisible(find.text('Яркий'));
    await tester.tap(find.text('Яркий'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.daySolid, isTrue);
    await tester.tap(find.text('Один акцент'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.twoAccents, isFalse);
    expect(find.text('Второй'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Цвет').first);
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.accent, accentPresets.first);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Сбросить оформление'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить оформление'));
    await tester.pumpAndSettle();
    expect(find.text('Оформление сброшено'), findsOneWidget);
    expect(c.store.prefs.value.accent, 0);
    expect(c.store.prefs.value.twoAccents, isTrue);
    expect(c.store.prefs.value.roundCorners, isFalse);
    expect(c.store.prefs.value.daySolid, isFalse);
    await unmount(tester);
  });

  testWidgets('экран темы: плитки и свайп применяют тему', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/appearance-theme');
    expect(lookPresets.first.matches(c.store.prefs.value, platformDark: false), isTrue);
    await tester.tap(find.bySemanticsLabel('Тема Красная'));
    await tester.pumpAndSettle();
    final red = lookPresets[2];
    expect(c.store.prefs.value.accent, red.accent);
    expect(c.store.prefs.value.accent2, red.accent2);
    expect(red.matches(c.store.prefs.value, platformDark: false), isTrue);
    expect(lookPresets.first.matches(c.store.prefs.value, platformDark: false), isFalse);
    await tester.drag(find.byType(PageView).first, const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(lookPresets[3].matches(c.store.prefs.value, platformDark: false), isTrue);
    await tester.drag(find.bySemanticsLabel('Тема Розовая'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(lookPresets[4].matches(c.store.prefs.value, platformDark: false), isTrue);
    await tester.tap(find.bySemanticsLabel('Тема Розовая'));
    await tester.pumpAndSettle();
    expect(lookPresets[3].matches(c.store.prefs.value, platformDark: false), isTrue);
    await unmount(tester);
  });

  testWidgets('экран темы: солнце и луна переключают режим', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/appearance-theme');
    await tester.tap(find.bySemanticsLabel('Тёмный режим'));
    await tester.pumpAndSettle();
    expect(lookPresets[1].matches(c.store.prefs.value, platformDark: false), isTrue);
    await tester.tap(find.bySemanticsLabel('Светлый режим'));
    await tester.pumpAndSettle();
    expect(lookPresets[0].matches(c.store.prefs.value, platformDark: false), isTrue);
    await tester.tap(find.bySemanticsLabel('Тема Красная'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Тёмный режим'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.theme, ThemeChoice.dark);
    expect(c.store.prefs.value.accent, lookPresets[2].accent);
    await unmount(tester);
  });

  test('прозрачное меню включено сразу, выключается и сохраняется', () {
    expect(resolvePal(Pal.light, const Prefs()).glass, isTrue);
    expect(resolvePal(Pal.light, const Prefs().copyWith(glassMenu: false)).glass, isFalse);
    expect(Prefs.fromJson(const Prefs().copyWith(glassMenu: false).toJson()).glassMenu, isFalse);
    expect(Prefs.fromJson(const {}).glassMenu, isTrue);
  });

  testWidgets('прозрачное меню: переключатель в дополнительных настройках', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    expect(find.byType(BackdropFilter), findsWidgets);
    await go(tester, '/appearance-more');
    expect(find.text('Прозрачное меню'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.glassMenu, isFalse);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    await unmount(tester);
  });

  testWidgets('свой цвет: палитра и HEX', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/appearance-more');
    await tester.tap(find.bySemanticsLabel('Свой цвет').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2E7D32');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.accent, 0xFF2E7D32);
    await tester.tap(find.bySemanticsLabel('Свой цвет').first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '2E7D32');
    await unmount(tester);
  });

  testWidgets('цвета занятий на одном экране', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/appearance');
    await tester.ensureVisible(find.text('Цвета занятий'));
    await tester.tap(find.text('Цвета занятий'));
    await tester.pumpAndSettle();
    expect(find.text('ЛЕКЦИЯ'), findsOneWidget);
    expect(find.text('ПРАКТИКА'), findsOneWidget);
    expect(find.text('ЛАБОРАТОРНАЯ'), findsOneWidget);
    for (final label in ['КОНСУЛЬТАЦИЯ', 'КУРСОВАЯ', 'ЗАЧЁТ', 'ЭКЗАМЕН']) {
      await tester.ensureVisible(find.text(label));
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.ensureVisible(find.text('ПРАКТИКА'));
    await tester.tap(find.bySemanticsLabel('Цвет').at(accentPresets.length));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.kindColors['practice'], accentPresets.first);
    await unmount(tester);
  });

  testWidgets('о приложении: обновление и код тестировщика', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/about');
    expect(find.textContaining('Версия 1.0.0'), findsOneWidget);
    expect(find.text('Проверить обновления'), findsOneWidget);
    expect(find.text('Получать тестовые сборки'), findsNothing);
    await tester.ensureVisible(find.text('Код тестировщика'));
    await tester.tap(find.text('Код тестировщика'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'k7x2qd');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.betaCode, 'k7x2qd');
    expect(find.text('Получать тестовые сборки'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('обновление попадает в уведомления: точка на колокольчике и окно по тапу', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    expect(unreadNotices(c), 0);
    c.updates.value = const UpdateState(stage: UpdateStage.available, info: UpdateInfo(build: 99, version: '1.0.0', url: 'https://example.com/a.apk', sha256: 'a'));
    await tester.pumpAndSettle();
    expect(unreadNotices(c), 1);
    await go(tester, '/notifications');
    expect(find.text('Доступно обновление'), findsOneWidget);
    await tester.tap(find.text('Доступно обновление'));
    await tester.pumpAndSettle();
    expect(find.text('Обновить'), findsOneWidget);
    expect(find.bySemanticsLabel('Закрыть'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Закрыть'));
    await tester.pumpAndSettle();
    expect(unreadNotices(c), 0);
    expect(noticesOf(c).map((n) => n.id), contains('update:99'));
    c.updates.value = const UpdateState(stage: UpdateStage.upToDate);
    await tester.pumpAndSettle();
    expect(noticesOf(c).where((n) => n.id.startsWith('update:')), isEmpty);
    await unmount(tester);
  });

  testWidgets('карточки пар показывают полное имя преподавателя', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    c.tab.value = 1;
    await tester.pumpAndSettle();
    final lesson = c.model.value!.items(c.clock.value.today).firstWhere((x) => x.lesson.teachers.isNotEmpty).lesson;
    final full = lesson.teachers.map((t) => c.names[t.name] ?? t.name).join(', ');
    expect(full, isNot(lesson.teachers.map((t) => t.name).join(', ')));
    expect(find.text(full), findsWidgets);
    await unmount(tester);
  });

  testWidgets('обзор переключается на расписание выбранного преподавателя', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pumpAndSettle();
    c.store.setPrefs((p) => p.copyWith(activeTeacher: 'Агарков А.В.'));
    for (var i = 0; i < 30 && c.teacherModel.value == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    c.teacherModel.value = ScheduleModel(
      pkg: teacherPackage('Агарков А.В.', [SharedLesson(day: 5, num: 2, week: 'BOTH', subgroup: 0, subject: 'Предмет преподавателя', kind: 'lecture', rooms: ['8.705'], teachers: ['Агарков А.В.'], groups: ['ПИ-25а'])], c.model.value!.pkg),
      subgroup: 0,
      names: c.names,
      nowInstant: c.clock.now(),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Предмет преподавателя'), findsWidgets);
    c.store.setPrefs((p) => p.copyWith(activeTeacher: ''));
    await tester.pumpAndSettle();
    expect(find.textContaining('Предмет преподавателя'), findsNothing);
    await unmount(tester);
  });

  testWidgets('поиск: вкладка аудиторий сразу показывает все аудитории', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/search');
    await tester.tap(find.text('Аудитории'));
    await tester.pumpAndSettle();
    await pumpUntilFound(tester, find.text('8.705'));
    expect(find.text('Аудитории'), findsWidgets);
    expect(find.text('Свободно сейчас'), findsNothing);
    expect(find.text('8.705'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('расписание преподавателя открывается как обычное расписание с полным ФИО', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1);
    await pumpApp(tester, c);
    await go(tester, '/teacher?name=${Uri.encodeQueryComponent('Боднар А.В.')}');
    await pumpUntilFound(tester, find.text('Сделать моим'));
    expect(find.textContaining('Боднар Алина'), findsWidgets);
    await tester.tap(find.text('Сделать моим'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.activeTeacher, 'Боднар А.В.');
    await unmount(tester);
  });

  testWidgets('мои расписания: из режима преподавателя можно вернуться к своей группе', (tester) async {
    const name = 'Агарков А.В.';
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, stored: {
      'preferences': jsonEncode({'savedTeachers': [name]}),
    });
    await pumpApp(tester, c);
    c.store.setPrefs((p) => p.copyWith(activeTeacher: name));
    await go(tester, '/groups');
    expect(c.store.prefs.value.activeTeacher, name);
    await pumpUntilFound(tester, find.text('Вернуться к ПИ-25а'));
    await tester.tap(find.text('Вернуться к ПИ-25а'));
    await tester.pumpAndSettle();
    expect(c.store.prefs.value.activeTeacher, isEmpty);
    expect(c.store.prefs.value.lastTeacher, name);
    expect(find.text('Вернуться к ПИ-25а'), findsNothing);
    await unmount(tester);
  });
}
