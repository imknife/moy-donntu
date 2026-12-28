import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/subject_card.dart';
import 'appearance.dart';
import 'attendance_page.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';

Color subjectColor(Pal c, int value) => readableOn(Color(value), c.surface, ratio: 3);

void hideSubject(BuildContext context, AppController app, String subject) {
  app.store.setSubject(subject, (s) => s.copyWith(hidden: true));
  showToast(context, 'Предмет скрыт', action: 'Вернуть', onAction: () => app.store.setSubject(subject, (s) => s.copyWith(hidden: false)));
}

class SubjectsPage extends StatelessWidget {
  const SubjectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.store.subjects]),
      builder: (context, _) {
        final c = context.pal;
        final cards = app.store.subjects.value;
        final names = app.ownSubjects;
        return PageScaffold(title: 'Предметы', children: [
          if (names.isEmpty)
            EmptyBox(icon: 'people', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups'))
          else ...[
            SettingsGroup(top: 0, children: [SettingsRow(icon: 'knowledge', title: 'Предметы по курсам', onTap: () => context.open('plan'))]),
            SettingsGroup(children: [
              for (final name in names)
                if (cardOf(cards, name) case final card)
                  SettingsRow(
                    title: shownSubject(cards, name),
                    detail: [
                      if (card.short.isNotEmpty) name,
                      if (card.hidden) 'скрыт',
                      if (card.labsTotal > 0) 'лабы ${card.labsDone} из ${card.labsTotal}',
                    ].join(' · ').nonEmpty,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (card.hidden) AppIcon('hide', size: 18, color: c.muted),
                      if (card.color != 0) Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: subjectColor(c, card.color))),
                      const SizedBox(width: 8),
                      AppIcon('chevron', size: 18, color: c.muted),
                    ]),
                    onTap: () => showSubjectSheet(context, name),
                  ),
            ]),
          ],
        ]);
      },
    );
  }
}

extension on String {
  String? get nonEmpty => isEmpty ? null : this;
}

Future<void> showSubjectSheet(BuildContext context, String subject) {
  final app = context.app;
  return showAppSheet<void>(context, title: 'Предмет', subtitle: subject, builder: (_) => _SubjectBody(app: app, subject: subject));
}

class _SubjectBody extends StatefulWidget {
  const _SubjectBody({required this.app, required this.subject});
  final AppController app;
  final String subject;

  @override
  State<_SubjectBody> createState() => _SubjectBodyState();
}

class _SubjectBodyState extends State<_SubjectBody> {
  late final TextEditingController _short = TextEditingController(text: cardOf(widget.app.store.subjects.value, widget.subject).short);

  @override
  void dispose() {
    _short.dispose();
    super.dispose();
  }

  void _set(SubjectCard Function(SubjectCard s) change) => widget.app.store.setSubject(widget.subject, change);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.app.store.subjects,
        builder: (context, cards, _) {
          final c = context.pal;
          final card = cardOf(cards, widget.subject);
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SheetField(controller: _short, hint: 'Короткое название', onChanged: () => _set((s) => s.copyWith(short: _short.text.trim()))),
            const SheetLabel('Цвет'),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final value in [0, ...accentPresets])
                Tap(
                  label: value == 0 ? 'Без цвета' : 'Цвет предмета',
                  onTap: () => _set((s) => s.copyWith(color: value)),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: value == 0 ? c.surface : subjectColor(c, value), border: Border.all(color: card.color == value ? c.text : Colors.transparent, width: 2)),
                        alignment: Alignment.center,
                        child: value == 0 ? AppIcon('close', size: 16, color: c.muted) : null,
                      ),
                    ),
                  ),
                ),
            ]),
            const SheetLabel('Лабораторные'),
            SheetGroup(children: [
              StepperRow(title: 'Всего', value: card.labsTotal, onChanged: (v) => _set((s) => s.copyWith(labsTotal: v))),
              StepperRow(title: 'Сдано', value: card.labsDone, onChanged: (v) => _set((s) => s.copyWith(labsDone: v))),
            ]),
            const SizedBox(height: 16),
            SheetGroup(children: [
              SheetSwitchRow(title: 'Скрыть из расписания', detail: '', value: card.hidden, onChanged: (v) => _set((s) => s.copyWith(hidden: v))),
              SheetRow(
                title: 'Всё по предмету',
                onTap: () {
                  Navigator.of(context).pop();
                  context.open('subject', {'name': widget.subject});
                },
              ),
            ]),
          ]);
        },
      );
}
