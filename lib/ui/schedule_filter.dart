import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/store.dart';
import '../domain/schedule.dart';
import 'sheet.dart';
import 'share_sheet.dart';
import 'scope.dart';

const filterKinds = ['lecture', 'practice', 'lab', 'exam', 'credit', 'consultation', 'coursework'];

Future<void> showScheduleFilter(BuildContext context, AppController controller) {
  final store = controller.store;
  return showAppSheet<void>(
    context,
    title: 'Показывать',
    builder: (ctx) => ValueListenableBuilder<Prefs>(
      valueListenable: store.prefs,
      builder: (ctx, prefs, _) {
        final hidden = prefs.hiddenKinds.toSet();
        void toggleKind(String kind) {
          final next = {...hidden};
          if (!next.remove(kind)) next.add(kind);
          store.setPrefs((p) => p.copyWith(hiddenKinds: next.toList()));
        }

        void go(String route) {
          Navigator.of(ctx).pop();
          context.open(route);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetGroup(children: [
              SheetSwitchRow(title: 'Прошедшие пары', detail: 'Показывать серым', value: !prefs.hidePast, onChanged: (v) => store.setPrefs((p) => p.copyWith(hidePast: !v))),
              SheetSwitchRow(title: 'Отменённые', detail: 'Показывать зачёркнутыми', value: prefs.showCancelled, onChanged: (v) => store.setPrefs((p) => p.copyWith(showCancelled: v))),
              SheetSwitchRow(title: 'Окна', detail: 'Перерывы между парами', value: prefs.showGaps, onChanged: (v) => store.setPrefs((p) => p.copyWith(showGaps: v))),
            ]),
            const SizedBox(height: 8),
            SheetGroup(children: [
              SheetSwitchRow(title: 'Дни подряд', detail: 'Одной лентой', value: prefs.dayFeed, onChanged: (v) => store.setPrefs((p) => p.copyWith(dayFeed: v))),
              SheetSwitchRow(title: 'Отметки посещения', detail: 'Кнопки «Был» и «Не был»', value: prefs.markButtons, onChanged: (v) => store.setPrefs((p) => p.copyWith(markButtons: v))),
              SheetRow(title: 'Предметы', detail: 'Имена, цвета и скрытые', onTap: () => go('subjects')),
            ]),
            SheetLabel(prefs.hiddenKinds.isEmpty ? 'Типы пар' : 'Типы пар · скрыто ${prefs.hiddenKinds.length}'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in filterKinds) SheetChip(label: kindLabel[kind] ?? kind, selected: !hidden.contains(kind), onTap: () => toggleKind(kind)),
              ],
            ),
            SheetGroup(label: 'Расписание', children: [
              SheetRow(
                title: 'Поделиться',
                detail: 'Картинка, календарь или текст',
                onTap: () {
                  Navigator.of(ctx).pop();
                  final model = prefs.activeTeacher.isEmpty ? controller.model.value : controller.teacherModel.value;
                  if (model != null) showShareSheet(context, model: model, day: controller.clock.value.today);
                },
              ),
              SheetRow(title: 'Сессия', onTap: () => go('session')),
              SheetRow(title: 'Свои занятия', onTap: () => go('own-lessons')),
              SheetRow(title: 'Изменения в расписании', detail: 'Что поменялось в вашей группе', onTap: () => go('changes')),
              SheetRow(title: 'Звонки', detail: 'Время начала и конца пар', onTap: () => go('bells')),
            ]),
          ],
        );
      },
    ),
  );
}
