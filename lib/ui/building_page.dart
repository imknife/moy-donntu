import 'package:flutter/material.dart';

import '../data/specs.dart';
import '../domain/campus_places.dart';
import '../domain/directory.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'floor_plan.dart';
import 'flow_page.dart';
import 'not_found.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';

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
                if (floor != null) FloorPlanButton(building: widget.id, floor: floor),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Wrap(spacing: 6, runSpacing: 6, children: [for (final r in list) RoomCell(room: r, free: free.containsKey(r), until: free[r], onTap: () => _room(r))]),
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
