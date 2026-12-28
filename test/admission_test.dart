import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_lab/app.dart';
import 'package:flutter_lab/data/app_controller.dart';
import 'package:flutter_lab/data/share_files.dart';
import 'package:flutter_lab/domain/admission.dart';
import 'package:flutter_lab/domain/journal.dart';
import 'package:flutter_lab/domain/payments.dart';
import 'package:flutter_lab/ui/admission_page.dart';
import 'package:flutter_lab/ui/pay_page.dart';
import 'package:flutter_lab/ui/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _Sent implements Sharing {
  final sent = <ShareFile>[];
  @override
  Future<void> text(String text, {String? title}) async {}
  @override
  Future<void> files(List<ShareFile> files) async => sent.addAll(files);
  @override
  Future<String> save(ShareFile file) async => file.name;
}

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

  Future<AppController> start(WidgetTester tester, {bool chosen = true, Map<String, Object> stored = const {}, Map<String, Object> prefs = const {}, Sharing? sharing, Size size = const Size(420, 900)}) async {
    final c = await makeController(group: chosen ? 'ПИ-25а' : null, now: DateTime.utc(2026, 12, 28, 6), sharing: sharing ?? _Sent(), stored: {
      'preferences': jsonEncode({'onboarded': chosen, ...prefs}),
      ...stored,
    });
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(RepaintBoundary(key: screen, child: App(controller: c)));
    await settle(tester);
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    return c;
  }

  test('у каждого направления есть факультет, контакты и известные экзамены', () {
    for (final d in directions) {
      expect(facultyNames.keys, contains(d.faculty));
      expect(facultyContacts.keys, contains(d.faculty));
      expect(examSubjects.keys, contains(d.main));
      expect(d.choice.split('').every(examSubjects.containsKey), isTrue);
      expect(d.choice, isNot(contains(d.main)));
      expect(d.profiles, isNotEmpty);
    }
    expect([for (final d in directions) if (!d.specialist) d.places].reduce((a, b) => a + b), 767);
    expect([for (final d in directions) if (d.specialist) d.places].reduce((a, b) => a + b), 90);
  });

  test('подбор: сумма берёт лучший предмет на выбор и отсекает баллы ниже минимума', () {
    final d = directions.firstWhere((d) => d.code == '09.03.04');
    var who = const Applicant().toggle('r').toggle('m');
    expect(d.fits(who), isFalse);
    who = who.toggle('i');
    expect(d.fits(who), isTrue);
    expect(d.score(who), 0);
    who = who.withScore('r', 80).withScore('m', 70).withScore('i', 60).toggle('f').withScore('f', 75);
    expect(d.score(who), 225);
    expect(d.score(who.copyWith(bonus: 8)), 233);
    expect(d.fits(who.withScore('m', 39)), isFalse);
    expect(d.score(who.withScore('f', 40)), 210);
    expect(Applicant.fromJson(jsonDecode(jsonEncode(who.copyWith(bonus: 20, documents: {1, 3}).toJson())) as Map<String, dynamic>).toJson(), who.copyWith(bonus: 10, documents: {1, 3}).toJson());
  });

  test('назначение платежа собирается из известных данных', () {
    expect(payPurpose(dorm: true, name: 'Иванов Иван', group: 'ПИ-25а', number: '5'), endsWith('Иванов Иван, ИНН, группа ПИ-25а, общ. № 5'));
    expect(payPurpose(dorm: false, number: '5'), endsWith('Оплата за обучение ФГБОУ ВО «ДонНТУ», ФИО, ИНН'));
    for (final way in [sberDorm, sberStudy, psbAll]) {
      expect((way.code.length - 17) % 4, 0);
      expect(way.code.first >> (way.code.length - 7), 0x7f);
    }
  });

  testWidgets('раздел поступающим открывается до выбора группы', (tester) async {
    await start(tester, chosen: false);
    await tester.tap(find.text('Поступающим'));
    await settle(tester);
    expect(find.text('Шаги'), findsOneWidget);
    await tester.tap(find.text('Выбрать направление'));
    await settle(tester);
    expect(find.text('Какие экзамены сдаёте'), findsOneWidget);
  });

  testWidgets('подбор по экзаменам и карточка направления', (tester) async {
    final c = await start(tester);
    await open(tester, '/directions');
    for (final name in ['Русский язык', 'Математика (профиль)', 'Информатика']) {
      await tester.tap(find.text(name).first);
      await settle(tester);
    }
    expect(c.store.applicant.value.scores.keys, containsAll(['r', 'm', 'i']));
    await tester.enterText(find.byType(TextField).at(0), '80');
    await tester.enterText(find.byType(TextField).at(1), '70');
    await tester.enterText(find.byType(TextField).at(2), '90');
    await settle(tester);
    final row = find.text('Программная инженерия');
    await tester.scrollUntilVisible(row, 300, scrollable: find.descendant(of: find.byType(DirectionsPage), matching: find.byType(Scrollable)).first);
    await settle(tester);
    expect(find.text('240'), findsWidgets);
    await tester.tap(row);
    await settle(tester);
    expect(find.text('163\u00a0700\u00a0₽, заочно 36\u00a0000\u00a0₽'), findsOneWidget);
    await tester.tap(find.text('Выбрать направление'));
    await settle(tester);
    expect(c.store.applicant.value.picked, ['09.03.04|ФИСП']);
    expect(find.text('Убрать из моих'), findsOneWidget);
  });

  testWidgets('чек-лист документов сохраняется', (tester) async {
    final c = await start(tester);
    await open(tester, '/apply');
    await tester.tap(find.text(admissionDocuments.first));
    await settle(tester);
    expect(c.store.applicant.value.documents, {0});
  });

  testWidgets('шаги поступления отмечаются и сохраняются', (tester) async {
    final c = await start(tester);
    await open(tester, '/admission');
    await tester.tap(find.bySemanticsLabel('Отметить: Подать заявление'));
    await settle(tester);
    expect(c.store.applicant.value.done, {'sent'});
    expect(Applicant.fromJson(jsonDecode(jsonEncode(c.store.applicant.value.toJson())) as Map<String, dynamic>).done, {'sent'});
  });

  testWidgets('оплата: код меняется, картинка отправляется', (tester) async {
    final sent = _Sent();
    await start(tester, sharing: sent);
    await open(tester, '/pay');
    expect(find.text('Открыть Сбербанк'), findsOneWidget);
    await tester.tap(find.text('ПСБ'));
    await settle(tester);
    expect(find.text('Открыть ПСБ'), findsOneWidget);
    await tester.ensureVisible(find.text('Отправить QR-код'));
    await settle(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Отправить QR-код'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    expect(sent.sent.single.name, 'QR ПСБ Обучение и общежитие.png');
    expect(sent.sent.single.bytes.length, greaterThan(500));
  });

  testWidgets('журнал виден преподавателю и тем, кто его уже вёл', (tester) async {
    final c = await start(tester);
    bool shown() => servicesOf(c).any((s) => s.route == 'journal');
    expect(shown(), isFalse);
    c.store.setPrefs((p) => p.copyWith(activeTeacher: 'Иванов И.И.'));
    expect(shown(), isTrue);
    c.store.setPrefs((p) => p.copyWith(activeTeacher: ''));
    c.store.setJournal((j) => j.withClass(const ClassLog(subject: 'Базы данных', group: 'ПИ-25а', added: true)));
    expect(shown(), isTrue);
    await settle(tester);
  });

  const pages = ['admission', 'directions', 'apply', 'admission-events', 'admission-contacts', 'first-week', 'parents', 'pay', 'pay?for=study'];

  testWidgets('страницы помещаются на узком экране с крупным текстом', (tester) async {
    await start(tester, size: const Size(320, 640), prefs: {'largeText': true}, stored: {'applicant': jsonEncode(const Applicant(scores: {'r': 80, 'm': 70, 'i': 90}, bonus: 5).toJson())});
    for (final page in pages) {
      await open(tester, '/$page');
      expect(tester.takeException(), isNull, reason: page);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);
    }
  });

  final dir = Platform.environment['SHOT_DIR'];
  if (dir == null) return;

  test('коды оплаты картинками', () async {
    for (final way in [sberDorm, sberStudy, psbAll]) {
      File('$dir/qr-${way.code.length}-${way.title.length}.png').writeAsBytesSync(await qrPicture(way));
    }
  });

  for (final theme in ['light', 'dark']) {
    for (final (name, size) in [('', const Size(400, 1500)), if (theme == 'light') ('-320', const Size(320, 1500))]) {
      testWidgets('снимки $theme$name', (tester) async {
        await start(tester, size: size, prefs: {'theme': theme}, stored: {'applicant': jsonEncode(const Applicant(scores: {'r': 80, 'm': 70, 'i': 90}, bonus: 5, documents: {0, 1}, picked: ['09.03.04|ФИСП', '09.03.01|ФИСП']).toJson())});
        for (final page in [...pages, 'appearance', 'settings', 'links', 'plan', 'academic', 'session']) {
          await open(tester, '/$page');
          for (var i = 0; i < (page == 'plan' ? 8 : 1); i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
            await settle(tester);
          }
          final boundary = screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/adm-${page.replaceAll('?for=', '-')}-$theme$name.png').writeAsBytesSync(data!.buffer.asUint8List());
          });
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await settle(tester);
        }
      });
    }
  }
}
