import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../data/specs.dart';
import '../domain/directory.dart';
import '../domain/models.dart';
import '../domain/planned.dart';
import '../domain/room_display.dart';
import '../domain/saved.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'saved_schedules.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'sheet.dart';
import 'theme.dart';

const _statusDays = 45;

String _what(DayLesson it) => sessionKinds.contains(it.lesson.kind) ? kindLabel[it.lesson.kind]!.toLowerCase() : 'пара';

String nowLine(ScheduleModel model, DateTime today, int minute) {
  String place(DayLesson it) => roomsLabel(it.lesson) == noRoomLabel ? '' : ' · ауд. ${roomsLabel(it.lesson)}';
  switch (nowState(model.items(today), minute.toDouble())) {
    case NowLive(:final current):
      return 'Идёт до ${shortTime(current.bell.end)}${place(current)}';
    case NowBefore(:final next) || NowGap(:final next):
      return 'Следующая в ${shortTime(next.bell.start)}${place(next)}';
    case NowDone() || NowEmpty():
      for (var i = 1; i <= _statusDays; i++) {
        final day = addDays(today, i);
        final items = model.items(day);
        if (items.isEmpty) continue;
        final when = i == 1 ? 'Завтра' : '${dayShort[isoDay(day)]}, ${formatDayDate(day)}';
        return '$when в ${shortTime(items.first.bell.start)}, ${_what(items.first)}';
      }
      return dayOff(model.pkg, today) ?? 'Занятий нет';
  }
}

String roomLine(RoomDay day, int minute) {
  if (!day.known) return 'Нет в расписаниях';
  final status = roomStatus(day.busy, minute);
  if (status.busy) return 'Занята до ${minutesToTime(status.until!)}';
  return status.until == null ? 'Свободна до конца дня' : 'Свободна до ${minutesToTime(status.until!)}';
}

const _savedIcon = {SavedKind.group: 'people', SavedKind.teacher: 'teacher', SavedKind.room: 'room'};

String savedName(AppController app, SavedRef ref) => switch (ref.kind) {
      SavedKind.teacher => fullTeacherName(ref.name, app.names),
      SavedKind.room => 'Аудитория ${ref.name}',
      SavedKind.group => ref.name,
    };

String savedShort(AppController app, SavedRef ref) => app.store.prefs.value.savedLabels[ref.id] ?? ref.name;

void openSaved(BuildContext context, SavedRef ref) => switch (ref.kind) {
      SavedKind.group => context.open('group', {'group': ref.name}),
      SavedKind.teacher => context.open('teacher', {'name': ref.name}),
      SavedKind.room => context.open('room', {'room': ref.name}),
    };

void removeSaved(BuildContext context, AppController app, SavedRef ref) {
  final before = app.store.prefs.value;
  List<String> without(List<String> list) => [for (final x in list) if (x != ref.name) x];
  app.store.setPrefs((p) => p.copyWith(
        savedGroups: ref.kind == SavedKind.group ? without(p.savedGroups) : null,
        savedTeachers: ref.kind == SavedKind.teacher ? without(p.savedTeachers) : null,
        savedRooms: ref.kind == SavedKind.room ? without(p.savedRooms) : null,
        savedLabels: {for (final e in p.savedLabels.entries) if (e.key != ref.id) e.key: e.value},
      ));
  showToast(
    context,
    '${savedName(app, ref)} удалено',
    action: 'Вернуть',
    onAction: () => app.store.setPrefs((p) => p.copyWith(savedGroups: before.savedGroups, savedTeachers: before.savedTeachers, savedRooms: before.savedRooms, savedOrder: before.savedOrder, savedLabels: before.savedLabels)),
  );
}

class SavedList extends StatelessWidget {
  const SavedList({super.key, required this.items});
  final List<SavedRef> items;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: surfaceDecoration(c, 16),
      child: ReorderableListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: items.length,
        proxyDecorator: (child, _, _) => Material(color: c.soft, child: child),
        onReorderItem: (from, to) => app.store.setPrefs((p) => p.copyWith(savedOrder: [for (final r in moved(items, from, to)) r.id])),
        itemBuilder: (context, i) => Dismissible(
          key: ValueKey(items[i].id),
          direction: DismissDirection.endToStart,
          background: Container(color: c.danger, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24), child: AppIcon('trash', size: 22, color: c.surface)),
          onDismissed: (_) => removeSaved(context, app, items[i]),
          child: _SavedRow(item: items[i], index: i),
        ),
      ),
    );
  }
}

class _SavedRow extends StatelessWidget {
  const _SavedRow({required this.item, required this.index});
  final SavedRef item;
  final int index;

  Widget _status(BuildContext context) {
    final app = context.app;
    final now = app.clock.value;
    return switch (item.kind) {
      SavedKind.group => ResourceLine<GroupPackage>(spec: packageSpec(item.name), read: (pkg) => nowLine(app.modelOf(pkg), now.today, now.minute)),
      SavedKind.teacher => ResourceLine<List<SharedLesson>>(spec: teacherScheduleSpec(item.name), read: (lessons) => nowLine(app.teacherModelOf(item.name, lessons), now.today, now.minute)),
      SavedKind.room => ResourceLine<RoomDay>(spec: roomDaySpec(item.name, ymd(now.today)), read: (day) => roomLine(day, now.minute)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final label = app.store.prefs.value.savedLabels[item.id];
    final name = savedName(app, item);
    return ColoredBox(
      color: c.surface,
      child: Row(children: [
        Expanded(
          child: Tap(
            label: label ?? name,
            onTap: () => openSaved(context, item),
            onLongPress: () => showSavedSheet(context, item),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Row(children: [
                  IconTile(_savedIcon[item.kind]!, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label ?? name, style: T.subject.copyWith(color: c.text)),
                      if (label != null) Text(name, style: T.micro.copyWith(color: c.muted)),
                      _status(context),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
        Tap(label: 'Действия, ${label ?? name}', onTap: () => showSavedSheet(context, item), child: SizedBox(width: 44, height: 48, child: Center(child: AppIcon('more', size: 20, color: c.muted)))),
        ReorderableDragStartListener(
          index: index,
          child: Semantics(label: 'Переместить, ${label ?? name}', child: SizedBox(width: 44, height: 48, child: Center(child: AppIcon('grip', size: 20, color: c.muted)))),
        ),
      ]),
    );
  }
}

Future<void> showSavedSheet(BuildContext context, SavedRef ref) {
  final app = context.app;
  return showAppSheet<void>(
    context,
    title: savedName(app, ref),
    builder: (ctx) => _SavedBody(
      app: app,
      item: ref,
      onRemove: () {
        Navigator.of(ctx).pop();
        removeSaved(context, app, ref);
      },
    ),
  );
}

class _SavedBody extends StatefulWidget {
  const _SavedBody({required this.app, required this.item, required this.onRemove});
  final AppController app;
  final SavedRef item;
  final VoidCallback onRemove;

  @override
  State<_SavedBody> createState() => _SavedBodyState();
}

class _SavedBodyState extends State<_SavedBody> {
  late final TextEditingController _label = TextEditingController(text: widget.app.store.prefs.value.savedLabels[widget.item.id] ?? '');

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  void _save() {
    final text = _label.text.trim();
    widget.app.store.setPrefs((p) => p.copyWith(savedLabels: {for (final e in p.savedLabels.entries) if (e.key != widget.item.id) e.key: e.value, if (text.isNotEmpty) widget.item.id: text}));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetField(controller: _label, hint: 'Подпись, например «Научрук»'),
        const SizedBox(height: 16),
        SheetButton(label: 'Сохранить', onTap: _save),
        Tap(label: 'Удалить из сохранённых', onTap: widget.onRemove, child: Container(height: 48, alignment: Alignment.center, child: Text('Удалить из сохранённых', style: T.captionSemi.copyWith(color: context.pal.danger)))),
      ]);
}

class SavedChips extends StatelessWidget {
  const SavedChips({super.key, required this.app, required this.onOpen});
  final AppController app;
  final ValueChanged<SavedRef> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final items = app.store.prefs.value.saved;
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 44 * MediaQuery.textScalerOf(context).scale(14) / 14,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => Tap(
            label: 'Посмотреть, ${savedShort(app, items[i])}',
            onTap: () => onOpen(items[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.surface, borderRadius: rounded(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AppIcon(_savedIcon[items[i].kind]!, size: 16, color: c.muted),
                const SizedBox(width: 6),
                Text(savedShort(app, items[i]), style: T.captionSemi.copyWith(color: c.text)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
