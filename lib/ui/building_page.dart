import 'dart:io';

import 'package:flutter/material.dart';

import '../data/specs.dart';
import '../domain/campus_places.dart';
import '../domain/directory.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'flow_page.dart';
import 'icons.dart';
import 'not_found.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

class BuildingPage extends StatefulWidget {
  const BuildingPage({super.key, required this.id});
  final String id;

  @override
  State<BuildingPage> createState() => _BuildingPageState();
}

class _BuildingPageState extends State<BuildingPage> {
  String _filter = _all;

  static const _all = 'Все';
  static const _free = 'Свободны сейчас';

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final building = anyBuilding(widget.id);
    if (building == null) return const FlowPage(title: 'Корпус', children: [NothingFound(hint: '')]);
    final now = app.clock.value;
    final known = app.hub.watch(roomsSpec());
    final open = app.hub.watch(freeRoomsSpec(ymd(now.today), now.minute, building: int.parse(widget.id)));
    return ListenableBuilder(
      listenable: Listenable.merge([known, open, app.store.campus]),
      builder: (context, _) {
        final c = context.pal;
        final scheduled = {for (final r in known.value.data?.free ?? const <FreeRoom>[]) if ('${r.building}' == widget.id) r.label};
        final free = {for (final r in open.value.data?.free ?? const <FreeRoom>[]) r.label: r.freeUntil};
        final rooms = roomsOf(widget.id, scheduled);
        final groups = {for (final r in rooms) roomGroup(r)};
        final shown = rooms.where((r) => _filter == _all || (_filter == _free ? free.containsKey(r) : roomGroupNames[roomGroup(r)] == _filter));
        final floors = floorsOf(shown);
        return FlowPage(title: buildingName(widget.id), detail: '${building.address}, ${rooms.length} ${plural(rooms.length, 'кабинет', 'кабинета', 'кабинетов')}', children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 0, 6),
            child: ChipRow(
              options: [_all, if (free.isNotEmpty) _free, for (final g in RoomGroup.values) if (groups.contains(g)) roomGroupNames[g]!],
              value: _filter,
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          if (floors.isEmpty) const Padding(padding: EdgeInsets.all(20), child: NothingFound(hint: '')),
          for (final (i, (floor, list)) in floors.indexed) ...[
            if (i > 0) const FlowRule(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 4),
              child: Row(children: [
                Expanded(child: Text(floorTitle(floor), style: T.heading.copyWith(color: c.text))),
                if (floor != null) _plan(context, floor),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Wrap(spacing: 6, runSpacing: 6, children: [for (final r in list) _cell(context, r, free.containsKey(r))]),
            ),
          ],
          if (officesOf(widget.id).isNotEmpty && _filter == _all) ...[
            const FlowRule(),
            const FlowHead('Здесь находятся'),
            for (final o in officesOf(widget.id)) FlowLine(icon: o.kind == OfficeKind.chair ? 'teacher' : 'info', title: o.title, detail: o.rooms.join(', '), chevron: false, onTap: () => _room(o.rooms.first)),
          ],
        ]);
      },
    );
  }

  Widget _plan(BuildContext context, int floor) {
    final c = context.pal;
    final key = CampusNotes.planKey(widget.id, floor);
    final path = context.app.store.campus.value.plans[key];
    return Tap(
      label: path == null ? 'Добавить фото плана: $floor этаж' : 'План: $floor этаж',
      onTap: () => path == null ? _addPlan(key) : _showPlan(key, path, floor),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(path == null ? 'camera' : 'campus', size: 18, color: c.link),
          const SizedBox(width: 6),
          Text('План'.cased, style: T.captionSemi.copyWith(color: c.link)),
        ]),
      ),
    );
  }

  Future<void> _addPlan(String key) async {
    final picked = await showChoiceSheet(context, title: 'План этажа', options: const ['Сфотографировать', 'Выбрать из галереи'], selected: -1);
    if (picked == null || !mounted) return;
    final app = context.app;
    String? path;
    try {
      path = await app.files.photo(camera: picked == 0, keep: app.store.photoPaths);
    } catch (_) {
      if (mounted) showToast(context, 'Не удалось открыть ${picked == 0 ? 'камеру' : 'фото'}');
      return;
    }
    if (path != null) app.store.setCampus(app.store.campus.value.withPlan(key, path));
  }

  Future<void> _showPlan(String key, String path, int floor) => showAppSheet<void>(
        context,
        title: '${buildingName(widget.id)}, ${floorTitle(floor).toLowerCase()}',
        tall: true,
        scrollable: false,
        builder: (ctx) => Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: rounded(16),
              child: InteractiveViewer(maxScale: 8, child: SizedBox.expand(child: Image.file(File(path), fit: BoxFit.contain, cacheWidth: 2200, errorBuilder: (_, _, _) => Center(child: Text('Фото не найдено', style: T.body.copyWith(color: ctx.pal.muted)))))),
            ),
          ),
          const VGap(10),
          PrimaryButton(
            label: 'Удалить фото',
            secondary: true,
            onTap: () async {
              final app = context.app;
              if (!await confirm(ctx, title: 'Удалить фото?')) return;
              app.store.setCampus(app.store.campus.value.withPlan(key, null));
              if (ctx.mounted) Navigator.of(ctx).pop();
              await app.files.delete(path);
            },
          ),
        ]),
      );

  Widget _cell(BuildContext context, String room, bool free) {
    final c = context.pal;
    final group = roomGroup(room);
    final icon = switch (group) { RoomGroup.computer => 'computer', RoomGroup.lab => 'lab', RoomGroup.office => 'teacher', RoomGroup.study => null };
    return Tap(
      label: '$room, ${roomNote(room)}${free ? ', свободна' : ''}',
      onTap: () => _room(room),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: free ? c.tint : c.background, borderRadius: rounded(10)),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[AppIcon(icon, size: 14, color: free ? c.link : c.muted), const SizedBox(width: 5)],
          Text(room.substring(room.indexOf('.') + 1), style: T.subject.copyWith(color: free ? c.link : c.text)),
        ]),
      ),
    );
  }

  void _room(String room) => showAppSheet<void>(
        context,
        title: room,
        subtitle: [if (floorOf(room) != null) floorTitle(floorOf(room)), ?roomKind(room), for (final o in officesIn(room)) o.title].join(' · '),
        builder: (ctx) => Row(children: [
          Expanded(
            child: PrimaryButton(
              label: 'Маршрут',
              onTap: () {
                Navigator.of(ctx).pop();
                context.open('campus', {'to': room});
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PrimaryButton(
              label: 'Занятость',
              secondary: true,
              onTap: () {
                Navigator.of(ctx).pop();
                context.open('room', {'room': room});
              },
            ),
          ),
        ]),
      );
}
