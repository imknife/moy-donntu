import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/reminder.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'deadline_sheet.dart';
import 'derived.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'theme.dart';

typedef PlannedReminder = ({int at, String title, String body, SetReminder? lesson, String? deadline});

List<PlannedReminder> activeReminders(AppController app, int nowMillis) => [
      for (final r in app.store.reminders.value)
        if (r.at > nowMillis) (at: r.at, title: r.title, body: r.body, lesson: r, deadline: null),
      for (final d in app.store.deadlines.value)
        if (!d.done)
          if (deadlineTrigger(d) case final at? when at > nowMillis) (at: at, title: d.title, body: 'Дедлайн', lesson: null, deadline: d.id),
    ]..sort((a, b) => a.at - b.at);

String reminderWhen(int millis) {
  final at = toMsk(DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true));
  return '${dayShort[isoDay(at)]}, ${formatDayDate(at)}, ${minutesToTime(at.hour * 60 + at.minute)}';
}

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key});

  Future<void> _cancel(AppController app, PlannedReminder r) async {
    final lesson = r.lesson;
    if (lesson != null) {
      app.store.removeReminder(lesson.id);
      await app.native.cancelManual(lesson.id);
      return;
    }
    final item = app.store.deadlines.value.where((d) => d.id == r.deadline).firstOrNull;
    if (item == null) return;
    app.store.saveDeadline(item.copyWith(clearRemind: true));
    await cancelDeadlineReminder(app, item.id);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.reminders, app.store.deadlines, app.clock]),
      builder: (context, _) {
        final list = activeReminders(app, app.clock.now().millisecondsSinceEpoch);
        return GroupedPage(title: 'Поставленные', children: [
          if (list.isEmpty)
            const EmptyBox(icon: 'bell', title: 'Напоминаний нет')
          else
            SettingsGroup(children: [
              for (final r in list)
                SettingsRow(
                  icon: r.lesson == null ? 'deadline' : 'bell',
                  title: r.title,
                  detail: '${reminderWhen(r.at)} · ${r.body}',
                  trailing: Tap(label: 'Отменить напоминание', onTap: () => _cancel(app, r), child: Padding(padding: const EdgeInsets.all(8), child: Text('Отменить', style: T.captionSemi.copyWith(color: c.danger)))),
                ),
            ]),
        ]);
      },
    );
  }
}
