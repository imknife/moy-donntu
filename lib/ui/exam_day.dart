import 'package:flutter/material.dart';

import '../data/session_items.dart';
import '../domain/exam_kit.dart';
import '../domain/exam_topics.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'lesson_card.dart';
import 'motion.dart';
import 'scope.dart';
import 'session_page.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

const alarmBefore = 120;

class ExamDayCard extends StatelessWidget {
  const ExamDayCard({super.key, required this.item, required this.today, required this.minute});
  final SessionItem item;
  final DateTime today;
  final int minute;

  Future<void> _alarm(BuildContext context, int at) async {
    final placed = await context.app.native.setAlarm(at, item.lesson.lesson.subject);
    if (!placed && context.mounted) showToast(context, 'Не удалось открыть будильник');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final app = context.app;
    final lesson = item.lesson.lesson;
    final bell = item.lesson.bell;
    final teacher = teachersLabel(lesson, app.names);
    final left = bell.startMinutes - minute;
    final tomorrow = !sameDay(item.date, today);
    final alarm = bell.startMinutes - alarmBefore;
    final topics = topicsOf(app.store.topics.value, lesson.subject);
    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      onTap: () => openPreparation(context, item),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(shortTime(bell.start), style: T.numeral.copyWith(color: c.text)))),
          const SizedBox(width: 12),
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(tomorrow ? 'Завтра' : (left > 0 ? 'Через ${formatDuration(left)}' : 'Уже идёт'), style: T.subject.copyWith(color: c.link))),
        ]),
        const SizedBox(height: 12),
        Text(lesson.subject, style: T.heading.copyWith(color: c.text)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          KindChip(kind: lesson.kind, solid: true),
          if (roomsLabel(lesson) != noRoomLabel) Text('ауд. ${roomsLabel(lesson)}', style: T.subject.copyWith(color: c.text)),
        ]),
        if (teacher.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(teacher, style: T.caption.copyWith(color: c.muted))),
        if (topics.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: ReadinessBar(topics: topics)),
        const SizedBox(height: 8),
        KitList(date: ymd(item.date)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: PrimaryButton(label: topics.isEmpty ? 'Добавить билеты' : 'Повторить билеты', onTap: () => context.open(topics.isEmpty ? 'exam' : 'cards', {'subject': lesson.subject}))),
          if (tomorrow && app.native.available && alarm > 0 && minute > alarm) ...[
            const SizedBox(width: 8),
            Tap(
              label: 'Будильник на ${minutesToTime(alarm)}',
              onTap: () => _alarm(context, alarm),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: c.background, borderRadius: rounded(14)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon('deadline', size: 18, color: c.text), const SizedBox(width: 6), Text(minutesToTime(alarm), style: T.subject.copyWith(color: c.text))]),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}

class KitList extends StatefulWidget {
  const KitList({super.key, required this.date});
  final String date;

  @override
  State<KitList> createState() => _KitListState();
}

class _KitListState extends State<KitList> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final store = context.app.store;
    return ValueListenableBuilder<ExamKit>(
      valueListenable: store.kit,
      builder: (context, kit, _) {
        final taken = kit.takenOn(widget.date);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tap(
            label: 'Взять с собой, ${taken.length} из ${kit.items.length}',
            onTap: () => setState(() => _open = !_open),
            child: SizedBox(
              height: scaled(context, 44),
              child: Row(children: [
                Expanded(child: Text('Взять с собой', style: T.subject.copyWith(color: c.text))),
                Text('${taken.length} из ${kit.items.length}', style: T.captionSemi.copyWith(color: c.muted)),
                const SizedBox(width: 6),
                AnimatedRotation(turns: _open ? 0.25 : 0, duration: context.moving(Motion.move), curve: Motion.enter, child: AppIcon('chevron', size: 16, color: c.muted)),
              ]),
            ),
          ),
          Reveal(
            open: _open,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final item in kit.items)
              Tap(
                label: '$item, ${taken.contains(item) ? 'взято' : 'не взято'}',
                onTap: () {
                  taken.contains(item) ? Motion.tick() : Motion.done();
                  store.setKit(kit.toggled(item, widget.date));
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(children: [
                    CheckDraw(done: taken.contains(item), fill: c.link, ink: c.onLink, ring: c.axis),
                    const SizedBox(width: 12),
                    Expanded(child: Text(item, style: T.subject.copyWith(color: taken.contains(item) ? c.muted : c.text))),
                  ]),
                ),
              ),
            Tap(label: 'Изменить список', onTap: () => showKitSheet(context), child: SizedBox(height: 44, child: Align(alignment: Alignment.centerLeft, child: Text('Изменить', style: T.captionSemi.copyWith(color: c.link))))),
            ]),
          ),
        ]);
      },
    );
  }
}

Future<void> showKitSheet(BuildContext context) {
  final store = context.app.store;
  return showAppSheet<void>(
    context,
    title: 'Взять с собой',
    builder: (_) => ValueListenableBuilder<ExamKit>(
      valueListenable: store.kit,
      builder: (context, kit, _) => Column(children: [
        for (final item in kit.items)
          Row(children: [
            Expanded(child: Text(item, style: T.subject.copyWith(color: context.pal.text))),
            Tap(label: 'Убрать: $item', onTap: () => store.setKit(kit.without(item)), child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('trash', size: 18, color: context.pal.muted)))),
          ]),
        const SizedBox(height: 8),
        _KitField(onAdd: (text) => store.setKit(store.kit.value.withItem(text))),
      ]),
    ),
  );
}

class _KitField extends StatefulWidget {
  const _KitField({required this.onAdd});
  final ValueChanged<String> onAdd;

  @override
  State<_KitField> createState() => _KitFieldState();
}

class _KitFieldState extends State<_KitField> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    widget.onAdd(_text.text);
    setState(_text.clear);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        SheetField(controller: _text, hint: 'Калькулятор, вода', onChanged: () => setState(() {}), onSubmitted: _add),
        const SizedBox(height: 12),
        SheetButton(label: 'Добавить', enabled: _text.text.trim().isNotEmpty, onTap: _add),
      ]);
}
