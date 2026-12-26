import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/resources.dart';
import '../data/schedule_model.dart';
import '../domain/planned.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'theme.dart';

List<String> _toggled(List<String> list, String item) => list.contains(item) ? [for (final x in list) if (x != item) x] : [...list, item];

void toggleSavedGroup(AppController app, String code) => app.store.setPrefs((p) => p.copyWith(savedGroups: _toggled(p.savedGroups, code)));

void toggleSavedTeacher(AppController app, String name) => app.store.setPrefs((p) => p.copyWith(savedTeachers: _toggled(p.savedTeachers, name)));

String todaySummary(ScheduleModel model, DateTime today) {
  final items = model.items(today);
  if (items.isEmpty) return dayOff(model.pkg, today) ?? 'Сегодня пар нет';
  final from = shortTime(items.first.bell.start);
  final to = shortTime(minutesToTime(items.map((x) => x.bell.endMinutes).reduce((a, b) => a > b ? a : b)));
  final only = {for (final x in items) x.lesson.kind};
  final what = only.length == 1 && sessionKinds.contains(only.first) && pairsCount(items) == 1 ? kindLabel[only.first]! : pluralLessons(pairsCount(items));
  return 'Сегодня $what · $from–$to';
}

void toggleSavedRoom(AppController app, String room) => app.store.setPrefs((p) => p.copyWith(savedRooms: _toggled(p.savedRooms, room)));

class StarButton extends StatelessWidget {
  const StarButton({super.key, required this.saved, required this.onTap});
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: saved ? 'Убрать из сохранённых' : 'Сохранить расписание',
      onTap: onTap,
      child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('star', size: 20, color: saved ? c.link : c.muted))),
    );
  }
}

class ScheduleRow extends StatelessWidget {
  const ScheduleRow({super.key, required this.icon, required this.title, this.detail, required this.onTap, required this.saved, required this.onStar, this.current = false});
  final String icon;
  final String title;
  final Widget? detail;
  final VoidCallback onTap;
  final bool saved;
  final VoidCallback onStar;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Row(children: [
      Expanded(
        child: Tap(
          label: title,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
              child: Row(children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: current ? c.tint : c.background, borderRadius: rounded(10)),
                  alignment: Alignment.center,
                  child: AppIcon(current ? 'check' : icon, size: 20, color: current ? c.link : c.text),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.subject.copyWith(color: c.text)), ?detail])),
              ]),
            ),
          ),
        ),
      ),
      StarButton(saved: saved, onTap: onStar),
      const SizedBox(width: 4),
    ]);
  }
}

class ResourceLine<D> extends StatelessWidget {
  const ResourceLine({super.key, required this.spec, required this.read});
  final ResourceSpec<D> spec;
  final String Function(D data) read;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ResourceState<D>>(
        valueListenable: context.app.hub.watch(spec),
        builder: (context, state, _) {
          final data = state.data;
          return Text(data == null ? '' : read(data), style: T.micro.copyWith(color: context.pal.muted));
        },
      );
}
