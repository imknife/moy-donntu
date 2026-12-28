import 'package:flutter/material.dart';
import 'package:flutter_lab/domain/deadline.dart';
import 'package:flutter_lab/domain/exam_topics.dart';
import 'package:flutter_lab/domain/pet_mood.dart';
import 'package:flutter_lab/domain/session_result.dart';
import 'package:flutter_lab/ui/fox.dart';
import 'package:flutter_lab/ui/fox_actor.dart';
import 'package:flutter_lab/ui/pet.dart';
import 'package:flutter_lab/ui/season_sky.dart';
import 'package:flutter_lab/ui/sheet.dart';
import 'package:flutter_lab/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contrast_test.dart' show ratio;
import 'support.dart';

const _still = {'preferences': '{"theme":"light","onboarded":true}', 'season': '{"last":"2026-12-29"}'};

Future<void> _step(WidgetTester tester, int millis) async {
  for (var i = 0; i < millis; i += 40) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

Future<void> _toEnd(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 40));
  }
  await _step(tester, 900);
}

void main() {
  setUpAll(loadFonts);

  test('в шаге опорная лапа стоит на месте, а тело едет', () {
    for (final gait in [0.0, 1.0]) {
      final pose = FoxPose();
      const steps = 400;
      for (var leg = 0; leg < 4; leg++) {
        double? before;
        var grounded = 0;
        for (var i = 0; i < steps; i++) {
          final phase = i / steps;
          foxPose(pose, FoxMode.run, 0, phase: phase, gait: gait);
          final foot = pose.foot(leg);
          final world = foot.dx + phase * strideOf(gait);
          if (foot.dy >= foxGround - 2.11) {
            grounded++;
            if (before != null) expect((world - before).abs(), lessThan(0.02), reason: 'лапа $leg, шаг $i');
            before = world;
          } else {
            before = null;
          }
        }
        expect(grounded, greaterThan(steps * 0.2));
      }
    }
  });

  test('в шаге всегда есть опора, в беге есть полёт', () {
    int most(double gait, bool low) {
      final pose = FoxPose();
      var least = 4;
      for (var i = 0; i < 100; i++) {
        foxPose(pose, FoxMode.run, 0, phase: i / 100, gait: gait);
        final down = [for (var leg = 0; leg < 4; leg++) if (pose.foot(leg).dy >= foxGround - 2.11) leg].length;
        if (down < least) least = down;
      }
      return least;
    }

    expect(most(0, true), greaterThanOrEqualTo(2));
    expect(most(1, true), 0);
  });

  test('позы переходят без скачков', () {
    final fox = FoxActor(x: 0)..play([const FoxGo(120), const FoxGo(420, run: true), const FoxGo(300), for (final mode in FoxMode.values) if (mode != FoxMode.run && mode != FoxMode.push && mode != FoxMode.jump) FoxDo(mode, 0.7), const FoxHop(), const FoxLeap(360, 90), const FoxLeap(400, 0)]);
    var before = fox.shown.head, x = fox.x, y = fox.y;
    for (var i = 0; i < 6000 && !fox.settled; i++) {
      fox.advance(1 / 120);
      expect((fox.shown.head - before).distance, lessThan(1.7), reason: '${fox.mode} ${fox.time}');
      expect((fox.x - x).abs(), lessThan(3), reason: '${fox.mode}');
      expect((fox.y - y).abs(), lessThan(5), reason: '${fox.mode}');
      before = fox.shown.head;
      x = fox.x;
      y = fox.y;
    }
    expect(fox.settled, isTrue);
    expect(fox.x, 400);
    expect(fox.y, 0);
  });

  test('настроение и повод', () {
    final today = DateTime.utc(2027, 1, 12);
    expect(petMood(minute: 30, today: today), PetMood.sleepy);
    expect(petMood(minute: 600, today: today), PetMood.calm);
    expect(petMood(minute: 600, today: today, exam: DateTime.utc(2027, 1, 13)), PetMood.study);
    expect(petMood(minute: 600, today: today, exam: DateTime.utc(2027, 1, 16)), PetMood.calm);
    expect(petMood(minute: 600, today: today, results: const [ExamResult(subject: 'А', kind: 'exam', mark: 2, date: '2027-01-12')]), PetMood.sorry);
    expect(petMood(minute: 600, today: today, results: const [ExamResult(subject: 'А', kind: 'exam', mark: 2, date: '2027-01-02')]), PetMood.calm);
    const before = PetFacts(known: 2, closed: 1);
    expect(petCue(before, const PetFacts(known: 3, closed: 1)), PetCue.ticket);
    expect(petCue(before, const PetFacts(known: 2, closed: 2)), PetCue.deadline);
    expect(petCue(before, const PetFacts(known: 2, closed: 1, failed: 1)), PetCue.failed);
    expect(petCue(before, const PetFacts(known: 1, closed: 1)), isNull);
  });

  test('лисёнок виден на фоне', () {
    expect(ratio(const Color(foxCoat), Pal.light.background), greaterThanOrEqualTo(3));
    expect(ratio(const Color(foxCoat), Pal.darkPal.background), greaterThanOrEqualTo(3));
  });

  testWidgets('над содержимым питомец спрятан и не ловит касания', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 29, 8), stored: _still);
    await pumpApp(tester, c);
    c.tab.value = 0;
    await _step(tester, 3000);
    final pet = tester.state<SeasonPetState>(find.byType(SeasonPet));
    expect(pet.depth, 1);
    final hit = tester.hitTestOnBinding(pet.place);
    final box = tester.renderObject(find.descendant(of: find.byType(SeasonPet), matching: find.byType(CustomPaint)));
    expect(hit.path.any((e) => e.target == box), isFalse);
    await _toEnd(tester);
    await _step(tester, 1400);
    expect(pet.depth, 0);
    expect(tester.hitTestOnBinding(pet.place).path.any((e) => e.target == box), isTrue);
    await tester.tapAt(pet.place);
    await tester.pump();
    expect(c.store.season.value.pats, 1);
    c.tab.value = 1;
    await _step(tester, 300);
    expect(pet.depth, 1);
    await unmount(tester);
  });

  testWidgets('радуется билету и дедлайну, сочувствует двойке', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 29, 8), stored: _still);
    await pumpApp(tester, c);
    c.tab.value = 0;
    await _step(tester, 600);
    await _toEnd(tester);
    await _step(tester, 2600);
    final pet = tester.state<SeasonPetState>(find.byType(SeasonPet));
    expect(pet.depth, 0);
    c.store.setTopics(const [ExamTopic(id: 't', subject: 'А', title: 'Билет', done: true)]);
    await _step(tester, 520);
    expect(pet.mode, FoxMode.wave);
    await _step(tester, 4000);
    c.store.saveDeadline(const Deadline(id: 'd', title: 'Лаба', due: '2026-12-20', createdAt: '', done: true));
    await _step(tester, 520);
    expect(pet.mode, FoxMode.wave);
    await _step(tester, 5000);
    c.store.setResult(const ExamResult(subject: 'А', kind: 'exam', mark: 2, date: '2026-12-29'));
    await _step(tester, 700);
    expect(pet.mode, FoxMode.sad);
    await unmount(tester);
  });

  testWidgets('ночью спит, без движения стоит на месте', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 28, 22), stored: _still);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, c);
    c.tab.value = 0;
    await tester.pumpAndSettle();
    final pet = tester.state<SeasonPetState>(find.byType(SeasonPet));
    expect(pet.mode, FoxMode.sleep);
    expect(tester.hasRunningAnimations, isFalse);
    await unmount(tester);
  });

  testWidgets('снег останавливается после двух проходов и под листом', (tester) async {
    final c = await makeController(group: 'ПИ-25а', subgroup: 1, now: DateTime.utc(2026, 12, 29, 8), stored: {'preferences': '{"theme":"light","onboarded":true,"pet":false}', 'season': '{"last":"2026-12-29"}'});
    await pumpApp(tester, c);
    c.tab.value = 0;
    await _step(tester, 1500);
    expect(find.byType(SeasonSky), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    showAppSheet<void>(tester.element(find.byType(SeasonSky)), title: 'Лист', builder: (_) => const SizedBox(height: 100));
    await _step(tester, 1500);
    expect(tester.hasRunningAnimations, isFalse);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await _step(tester, 1500);
    expect(tester.hasRunningAnimations, isTrue);
    for (var i = 0; i < 42; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await _step(tester, 200);
    expect(tester.hasRunningAnimations, isFalse);
    c.tab.value = 2;
    await _step(tester, 500);
    c.tab.value = 0;
    await _step(tester, 800);
    expect(tester.hasRunningAnimations, isTrue);
    await unmount(tester);
  });
}
