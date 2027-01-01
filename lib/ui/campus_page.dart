import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/specs.dart';
import '../domain/campus.dart';
import '../domain/campus_map.dart';
import '../domain/campus_places.dart';
import '../domain/campus_plans.dart';
import '../domain/campus_route.dart';
import '../domain/campus_walk.dart';
import '../domain/directory.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'campus_map.dart';
import 'common.dart';
import 'derived.dart';
import 'floor_plan.dart';
import 'flow_page.dart';
import 'icons.dart';
import 'motion.dart';
import 'not_found.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'theme.dart';
import 'type_settings.dart';
import 'widgets.dart' show SegmentedPill;

class NextWalk {
  const NextWalk(this.from, this.to, this.lesson, this.today, this.day);
  final List<DayLesson> day;
  final Spot? from;
  final Spot to;
  final DayLesson lesson;
  final bool today;
}

NextWalk? nextWalk(BuildContext context) {
  final app = context.app;
  final model = app.model.value;
  if (model == null) return null;
  final now = app.clock.value;
  NextWalk? find(List<DayLesson> items, int minute, bool today) {
    final next = items.indexWhere((x) => (today ? x.bell.startMinutes > minute : true) && spotOf(x.lesson) != null);
    if (next < 0) return null;
    Spot? from;
    for (var i = next - 1; i >= 0 && from == null; i--) {
      from = spotOf(items[i].lesson);
    }
    return NextWalk(from, spotOf(items[next].lesson)!, items[next], today, items);
  }

  return find(model.items(now.today), now.minute, true) ?? find(nextStudyDay(model.pkg, now.today, model.subgroup, model.nowInstant)?.items ?? const [], 0, false);
}

enum _Side { from, to }

class CampusPage extends StatefulWidget {
  const CampusPage({super.key, this.building, this.from, this.to});
  final String? building;
  final String? from;
  final String? to;

  @override
  State<CampusPage> createState() => _CampusPageState();
}

class _CampusPageState extends State<CampusPage> {
  final MapCamera _camera = MapCamera();
  final GlobalKey<CampusMapState> _map = GlobalKey();
  final TextEditingController _query = TextEditingController();
  final FocusNode _field = FocusNode();
  final DraggableScrollableController _sheet = DraggableScrollableController();
  late Spot? _from = Spot.parse(widget.from);
  late Spot? _to = Spot.parse(widget.to);
  late Spot? _picked = _to != null ? null : Spot.parse(widget.building);
  late int? _floor = _floorFor(_to ?? _picked);
  String? _pinning;
  _Side? _side;
  RouteSide? _by;
  int? _leg;
  bool _touring = false;
  bool _searching = false;

  RouteShape get _shape => _from?.building == _to?.building ? RouteShape.none : routeShape(_from?.building, _to?.building, _by);

  List<WalkStep> _stepsOf(RouteShape shape) => shape.isEmpty ? const [] : walkSteps(shape, _from!.building, _to!.building);

  bool get _routing => _from != null || _to != null;

  @override
  void initState() {
    super.initState();
    _field.addListener(() {
      if (_field.hasFocus && !_searching) setState(() => _searching = true);
    });
    if (_to != null && _from == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final guess = nextWalk(context)?.from;
        if (guess != null && guess.building != _to!.building) setState(() => _from = guess);
      });
    }
  }

  @override
  void dispose() {
    _camera.dispose();
    _query.dispose();
    _field.dispose();
    _sheet.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _field.unfocus();
    _query.clear();
    setState(() {
      _searching = false;
      _side = null;
    });
  }

  static int? _floorFor(Spot? spot) => spot?.room == null || !campusShapes.containsKey(spot!.building) ? null : floorOf(spot.room!);

  void _choose(Spot spot) {
    final side = _side;
    _closeSearch();
    setState(() {
      _pinning = null;
      _by = null;
      _leg = null;
      switch (side) {
        case _Side.from:
          _from = spot;
        case _Side.to:
          _to = spot;
        case null:
          _from = null;
          _to = null;
          _picked = spot;
      }
      _floor = _floorFor(_to ?? _picked);
    });
    _rest();
  }

  void _route(Spot? from, Spot? to) {
    setState(() {
      _by = null;
      _leg = null;
      _from = from;
      _to = to;
      _picked = null;
      _pinning = null;
      _floor = _floorFor(to);
    });
    _rest();
  }

  void _clear() {
    setState(() {
      _by = null;
      _leg = null;
      _from = null;
      _to = null;
      _picked = null;
      _side = null;
      _pinning = null;
      _floor = null;
    });
    _rest();
  }

  void _rest() {
    if (!_sheet.isAttached) return;
    _sheet.animateTo(_height, duration: context.motionEnabled ? Motion.page : const Duration(milliseconds: 1), curve: Motion.enter);
  }

  void _level(int? floor) {
    HapticFeedback.selectionClick();
    setState(() {
      _floor = floor;
      _pinning = null;
      if (_picked?.room != null && floorOf(_picked!.room!) != floor) _picked = Spot(_picked!.building);
    });
  }

  bool _onPlate(Offset at, double reach) {
    final building = _to?.building ?? _picked!.building;
    final store = context.app.store;
    final spot = _pinning;
    if (spot != null) {
      if (!inside(at, campusShapes[building]!)) return true;
      HapticFeedback.mediumImpact();
      store.setCampus(store.campus.value.withPin(spot, planOf(building, _floor)?.roomAt(at)?.area.center ?? at));
      setState(() => _pinning = null);
      return true;
    }
    if (_to != null) return false;
    String? best;
    var near = reach;
    for (final e in _known(building, _floor!).entries) {
      final d = (planOf(building, _floor)?.roomAt(at)?.room ?? '') == e.key ? 0.0 : (e.value - at).distance;
      if (d < near) (best, near) = (e.key, d);
    }
    if (best == null) return inside(at, campusShapes[building]!);
    _choose(Spot(building, room: best));
    return true;
  }

  Map<String, int?> _freeNow(BuildContext context, {String? building}) {
    final app = context.app;
    final now = app.clock.value;
    final found = app.hub.watch(freeRoomsSpec(ymd(now.today), now.minute, building: building == null ? null : int.parse(building))).value.data?.free ?? const <FreeRoom>[];
    return found.any((r) => r.freeUntil != null) ? {for (final r in found) r.label: r.freeUntil} : const {};
  }

  void _pickSide(_Side side) {
    setState(() {
      _side = side;
      _searching = true;
    });
    _field.requestFocus();
  }

  static const double _height = 0.34;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final safe = MediaQuery.paddingOf(context);
    final app = context.app;
    final open = _to ?? _picked;
    final now = app.clock.value;
    final found = app.hub.watch(freeRoomsSpec(ymd(now.today), now.minute));
    return PopScope(
      canPop: _pinning == null && !_searching && !_routing && _picked == null,
      onPopInvokedWithResult: (done, _) {
        if (done) return;
        if (_pinning != null) return setState(() => _pinning = null);
        _searching ? _closeSearch() : _clear();
      },
      child: Scaffold(
        backgroundColor: c.background,
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(builder: (context, box) {
          final bottom = box.maxHeight * _height;
          final shape = _shape;
          return Stack(children: [
            Positioned.fill(
              child: ListenableBuilder(
                listenable: Listenable.merge([app.store.campus, found]),
                builder: (context, _) => CampusMap(
                key: _map,
                camera: _camera,
                selected: _picked?.building,
                from: _from?.building == _to?.building ? null : _from?.building,
                to: _to?.building,
                route: shape,
                leg: _leg == null ? null : _stepsOf(shape)[_leg!].line,
                onTour: (on) => setState(() => _touring = on),
                padding: EdgeInsets.fromLTRB(28, safe.top + 84, 28, bottom + 16),
                onTap: (id) {
                  if (id == null) return;
                  if (_from == null && _to != null && _to!.building != id) return _route(Spot(id), _to);
                  _choose(Spot(id));
                },
                floor: _floor,
                onPlate: _onPlate,
                pins: open == null || _floor == null ? const [] : _pins(context, open, _floor!),
              )),
            ),
            Positioned(left: 18, top: safe.top + 66, child: IgnorePointer(child: Text(open != null && planOf(open.building, _floor) != null ? '© OpenStreetMap, план donntu.ru' : '© OpenStreetMap', style: T.micro.copyWith(color: c.muted)))),
            Positioned(
              right: 12,
              top: safe.top + 72,
              child: _MapButtons(camera: _camera, map: _map),
            ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _height,
              minChildSize: 0.1,
              maxChildSize: 0.88,
              snap: true,
              snapSizes: const [_height],
              builder: (context, scroll) => DecoratedBox(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.35 : 0.1), blurRadius: 18, offset: const Offset(0, -2))],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  child: ListenableBuilder(
                    listenable: Listenable.merge([app.model, app.clock, app.store.campus, found]),
                    builder: (context, _) => ListView(
                      controller: scroll,
                      padding: EdgeInsets.only(top: 8, bottom: safe.bottom + 20),
                      children: [
                        Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.axis, borderRadius: BorderRadius.circular(2)))),
                        const SizedBox(height: 10),
                        ...(_routing ? _routeSheet(context) : (_picked != null ? _placeSheet(context, _picked!) : _homeSheet(context))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_pinning != null) Positioned(left: 12, right: 12, top: safe.top + 8, child: _pinBar(context)),
            if (_searching) Positioned.fill(child: ColoredBox(color: c.background, child: Padding(padding: EdgeInsets.only(top: safe.top + 68, bottom: MediaQuery.viewInsetsOf(context).bottom), child: _results(context)))),
            if (_pinning == null) Positioned(left: 12, right: 12, top: safe.top + 8, child: _bar(context)),
          ]);
        }),
      ),
    );
  }

  Map<String, Offset> _known(String building, int floor) => {...?planOf(building, floor)?.named, ...context.app.store.campus.value.pinsOf(building, floor)};

  List<RoomPin> _pins(BuildContext context, Spot open, int floor) {
    final free = _freeNow(context);
    return [
      for (final e in _known(open.building, floor).entries) RoomPin(e.key, e.value, free: free.containsKey(e.key), picked: e.key == open.room),
    ];
  }

  Widget _pinBar(BuildContext context) {
    final c = context.pal;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.only(left: 20),
      decoration: BoxDecoration(color: c.link, borderRadius: BorderRadius.circular(26)),
      child: Row(children: [
        Expanded(child: Text('Нажмите, где находится $_pinning', style: T.subject.copyWith(color: c.onLink))),
        Tap(label: 'Отмена', onTap: () => setState(() => _pinning = null), child: SizedBox(width: 52, height: 52, child: Center(child: AppIcon('close', size: 20, color: c.onLink)))),
      ]),
    );
  }

  Widget _bar(BuildContext context) {
    final c = context.pal;
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.1), blurRadius: 14, offset: const Offset(0, 2))],
      ),
      child: Row(children: [
        Tap(label: 'Назад', onTap: () => _searching ? _closeSearch() : Navigator.of(context).maybePop(), child: SizedBox(width: 50, height: 52, child: Center(child: AppIcon('back', size: 22, color: c.link)))),
        Expanded(
          child: TextField(
            controller: _query,
            focusNode: _field,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              final hit = searchPlaces(_query.text, extraRooms: _rooms(context)).firstOrNull;
              if (hit != null) _choose(hit.spot);
            },
            textInputAction: TextInputAction.search,
            style: T.body.copyWith(color: c.text),
            cursorColor: c.link,
            decoration: InputDecoration(
              hintText: switch (_side) { _Side.from => 'Откуда', _Side.to => 'Куда', null => 'Кабинет, кафедра, корпус' },
              hintStyle: T.body.copyWith(color: c.muted),
              hintMaxLines: 1,
              border: InputBorder.none,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        if (_query.text.isNotEmpty) Tap(label: 'Очистить', onTap: () => setState(_query.clear), child: SizedBox(width: 48, height: 52, child: Center(child: AppIcon('close', size: 18, color: c.muted)))) else const SizedBox(width: 16),
      ]),
    );
  }

  Iterable<String> _rooms(BuildContext context) => [for (final r in context.app.hub.watch(roomsSpec(), refresh: false).value.data?.free ?? const []) r.label as String];

  Widget _results(BuildContext context) {
    if (_query.text.trim().isEmpty) {
      return ListView(padding: const EdgeInsets.only(top: 4, bottom: 16), children: [
        for (final b in allBuildings) FlowLine(icon: 'campus', title: buildingName(b.id), detail: b.address ?? '', chevron: false, onTap: () => _choose(Spot(b.id))),
      ]);
    }
    final hits = searchPlaces(_query.text, extraRooms: _rooms(context));
    if (hits.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: const [NothingFound(hint: '')]);
    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      itemCount: hits.length,
      itemBuilder: (context, i) => FlowLine(icon: hits[i].icon, title: hits[i].title, detail: hits[i].detail, chevron: false, onTap: () => _choose(hits[i].spot)),
    );
  }

  List<Widget> _homeSheet(BuildContext context) {
    final c = context.pal;
    final walk = nextWalk(context);
    final moves = walk == null ? const <Transfer>[] : transfersOf(walk.day);
    final here = walk != null && walk.today ? (walk.from ?? walk.to).building : null;
    int far(String room) {
      final id = room.split('.').first;
      return here == null || here == id ? 0 : campusPathWalk(here, id)?.minutes ?? 99;
    }

    final free = _freeNow(context).entries.where((e) => anyBuilding(e.key.split('.').first) != null).toList()
      ..sort((a, b) {
        final near = far(a.key).compareTo(far(b.key));
        if (near != 0) return near;
        final long = (b.value ?? 9999).compareTo(a.value ?? 9999);
        return long != 0 ? long : compareRooms(a.key, b.key);
      });
    return [
      if (walk != null)
        NextStrip(
          label: '${walk.today ? 'Следующая пара' : 'Ближайшая пара'} в ${shortTime(walk.lesson.bell.start)}',
          title: walk.to.title,
          value: _walkText(walk.from, walk.to),
          onTap: () => walk.from == null || walk.from!.building == walk.to.building ? _choose(walk.to) : _route(walk.from, walk.to),
        ),
      if (walk != null && moves.isNotEmpty) ...[
        FlowHead(walk.today ? 'Переходы сегодня' : 'Переходы в этот день'),
        FlowTiles([
          for (final m in moves)
            FlowTile(
              icon: 'walk',
              title: '${m.from.title} → ${m.to.title}',
              value: m.minutes == null ? '' : '${m.minutes} мин',
              note: m.late ? 'Не успеть' : minutesToTime(m.start),
              alert: m.late,
              onTap: () => _route(m.from, m.to),
            ),
        ]),
      ],
      if (free.isNotEmpty) ...[
        FlowHead('Свободно сейчас', value: '${free.length}'),
        FlowTiles(columns: 3, [
          for (final e in free.take(5)) FlowTile(icon: 'room', title: e.key, note: e.value == null ? '' : 'до ${minutesToTime(e.value!)}', onTap: () => _choose(Spot(e.key.split('.').first, room: e.key))),
          FlowTile(icon: 'more', title: 'Все', onTap: () => context.open('rooms')),
        ]),
      ],
      const FlowHead('Корпуса'),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          for (final b in allBuildings)
            Tap(
              label: '${buildingName(b.id)}, ${b.address ?? ''}',
              onTap: () => _choose(Spot(b.id)),
              child: Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface, border: Border.all(color: c.link, width: 2)),
                child: ExcludeSemantics(child: FittedBox(child: Text(b.id, style: T.heading.copyWith(color: c.link)))),
              ),
            ),
        ]),
      ),
      const FlowHead('Рядом'),
      FlowTiles(columns: 3, [
        FlowTile(icon: 'food', title: 'Поесть', onTap: () => context.open('food')),
        FlowTile(icon: 'knowledge', title: 'Библиотека', onTap: () => _choose(const Spot('2', room: '2.134'))),
        FlowTile(icon: 'bed', title: 'Общежития', onTap: () => context.open('dorms')),
        if (free.isEmpty) FlowTile(icon: 'room', title: 'Свободно', onTap: () => context.open('rooms')),
        for (final (name, shape) in extraShapes)
          if (!name.startsWith('Общежитие')) FlowTile(icon: 'sport', title: name.split(' ').last.replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()), onTap: () => _map.currentState?.fit(boundsOf(shape).inflate(60))),
      ]),
    ];
  }

  String _walkText(Spot? from, Spot to) {
    if (from == null) return spotDetail(to);
    if (from.building == to.building) return 'Тот же корпус, ${spotDetail(to)}'.replaceFirst('${buildingName(to.building)}, ', '');
    final walk = campusPathWalk(from.building, to.building);
    return walk == null ? spotDetail(to) : '${walk.minutes} мин из корпуса ${from.building}';
  }

  List<Widget> _placeSheet(BuildContext context, Spot spot) {
    final c = context.pal;
    final room = spot.room;
    final here = room == null ? officesOf(spot.building) : officesIn(room);
    final from = nextWalk(context)?.from;
    final shown = campusShapes.containsKey(spot.building);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 8, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(spot.title, style: T.title.copyWith(color: c.text)),
              Text(room == null ? (anyBuilding(spot.building)?.address ?? '') : spotDetail(spot), style: T.body.copyWith(color: c.muted)),
              if (room != null && here.isEmpty) Text(roomNote(room), style: T.body.copyWith(color: c.text)),
            ]),
          ),
          Semantics(container: true, child: Tap(label: 'Закрыть', onTap: _clear, child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('close', size: 20, color: c.muted))))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: PrimaryButton(
              label: shown ? 'Маршрут' : 'На карте',
              onTap: () => shown ? _route(from == null || from.building == spot.building ? null : from, spot) : openLink(context, yandexMapsUrl(anyBuilding(spot.building)!)!),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: room == null ? PrimaryButton(label: 'Кабинеты', secondary: true, onTap: () => context.open('building', {'id': spot.building})) : PrimaryButton(label: 'Занятость', secondary: true, onTap: () => context.open('room', {'room': room}))),
        ]),
      ),
      const SizedBox(height: 10),
      if (room == null || _floor != null) ..._levels(context, spot),
      const SizedBox(height: 8),
      if (_floor == null || room != null) ...[
        for (final o in here)
          FlowLine(
            icon: o.kind == OfficeKind.chair ? 'teacher' : 'info',
            title: o.title,
            detail: o.rooms.join(', '),
            chevron: false,
            onTap: room == null ? () => _choose(Spot(o.building, room: o.rooms.first)) : null,
          ),
        for (final f in foodPlaces)
          if (room == null && f.building == spot.building) FlowLine(icon: 'food', title: f.title, onTap: () => context.open('food')),
      ],
      if (room != null) FlowLine(icon: 'campus', title: 'Все кабинеты корпуса ${spot.building}', onTap: () => context.open('building', {'id': spot.building})),
    ];
  }

  List<Widget> _levels(BuildContext context, Spot spot) {
    final app = context.app;
    final count = campusFloors[spot.building];
    if (count == null) return const [];
    final scheduled = _rooms(context);
    final floors = floorsOf(roomsOf(spot.building, scheduled));
    final numbers = {for (var i = 1; i <= count; i++) i, for (final (f, _) in floors) ?f}.toList()..sort();
    final floor = _floor;
    final list = floors.where((f) => f.$1 == floor).firstOrNull?.$2 ?? const <String>[];
    final free = _freeNow(context);
    final notes = app.store.campus.value;
    final mine = floor == null ? const <String, Offset>{} : notes.pinsOf(spot.building, floor);
    final room = spot.room;
    return [
      Padding(
        padding: const EdgeInsets.only(left: 16),
        child: _FloorRow(floors: numbers, value: floor, onChanged: _level),
      ),
      if (floor != null) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 8, 2),
          child: Row(children: [
            Expanded(child: Text('${floorTitle(floor)}, ${list.length} ${plural(list.length, 'кабинет', 'кабинета', 'кабинетов')}', style: T.heading.copyWith(color: context.pal.text))),
            if (planOf(spot.building, floor) == null) FloorPlanButton(building: spot.building, floor: floor),
          ]),
        ),
        if (room != null && planOf(spot.building, floor)?.named[room] == null)
          FlowLine(
            icon: 'pin',
            title: mine.containsKey(room) ? 'Убрать $room с карты' : 'Отметить $room на карте',
            chevron: false,
            onTap: () {
              if (mine.containsKey(room)) return app.store.setCampus(notes.withPin(room, null));
              setState(() => _pinning = room);
              _rest();
            },
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final r in list) RoomCell(room: r, free: free.containsKey(r), until: free[r], selected: r == room, onTap: () => _choose(Spot(spot.building, room: r))),
          ]),
        ),
        const SizedBox(height: 8),
        if (mine.isNotEmpty) FlowLine(icon: 'share', title: 'Поделиться отметками', detail: '${mine.length} ${plural(mine.length, 'кабинет', 'кабинета', 'кабинетов')}', chevron: false, onTap: () => app.sharing.text(pinsText(mine))),
        FlowLine(icon: 'copy', title: 'Вставить отметки', detail: 'Из скопированного сообщения', chevron: false, onTap: () => _paste(context)),
      ],
    ];
  }

  Future<void> _paste(BuildContext context) async {
    final store = context.app.store;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final found = parsePins(data?.text ?? '');
    if (found.isNotEmpty) store.setCampus(store.campus.value.withPins(found));
    if (context.mounted) showToast(context, found.isEmpty ? 'Скопируйте сообщение с отметками' : 'Добавлено: ${found.length}');
  }

  List<Widget> _routeSheet(BuildContext context) {
    final c = context.pal;
    final from = _from, to = _to;
    final summary = routeSummary(RouteEnds(from: from?.building, to: to?.building));
    final walk = nextWalk(context);
    final link = routeLink(RouteEnds(from: from?.building, to: to?.building));
    final stairs = stairsTime(from?.room == null ? null : floorOf(from!.room!), to?.room == null ? null : floorOf(to!.room!));
    final lesson = walk != null && walk.today && walk.to == to ? walk.lesson : null;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
        child: Row(children: [
          Expanded(
            child: Column(children: [
              _End(label: 'Откуда', spot: from, onTap: () => _pickSide(_Side.from)),
              const SizedBox(height: 6),
              _End(label: 'Куда', spot: to, filled: true, onTap: () => _pickSide(_Side.to)),
            ]),
          ),
          Column(children: [
            Tap(label: 'Убрать маршрут', onTap: _clear, child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('close', size: 20, color: c.muted)))),
            Tap(label: 'Поменять местами', onTap: () => _route(to, from), child: SizedBox(width: 48, height: 48, child: Center(child: AppIcon('swap', size: 20, color: c.link)))),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      ...switch (summary) {
        RouteWalk() => _walkSheet(context, summary, stairs, lesson),
        RouteSame() => [
            FlowLine(icon: 'walk', title: to?.room == null ? 'Это один корпус' : _climb(to!.room!), detail: to?.room == null ? '' : 'Из корпуса выходить не нужно'),
          ],
        RouteUnknown() => [const FlowLine(icon: 'walk', title: 'Пешком далеко', detail: 'Корпус 6 стоит отдельно')],
        null => const <Widget>[],
      },
      if (to != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: [
            Expanded(child: PrimaryButton(label: 'Кабинеты', secondary: true, onTap: () => context.open('building', {'id': to.building}))),
            const SizedBox(width: 8),
            Expanded(child: PrimaryButton(label: 'Яндекс Карты', secondary: true, onTap: () => openLink(context, link ?? yandexMapsUrl(anyBuilding(to.building)!)!))),
          ]),
        ),
    ];
  }

  List<Widget> _walkSheet(BuildContext context, RouteWalk summary, int stairs, DayLesson? lesson) {
    final c = context.pal;
    final from = _from!, to = _to!;
    final shape = _shape;
    final sides = routeSides(from.building, to.building);
    final ways = sides.keys.toList();
    final minutes = shape.isEmpty ? summary.minutes : shape.minutes;
    final meters = shape.isEmpty ? summary.meters : shape.meters;
    final steps = _stepsOf(shape);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
        child: Row(children: [
          Expanded(
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
              Text('${minutes + stairs} мин', style: T.display.copyWith(color: c.text, fontSize: 28, height: 1.2)),
              Text(metersText(meters), style: T.body.copyWith(color: c.muted)),
              if (lesson != null) Text('выйти до ${minutesToTime(lesson.bell.startMinutes - minutes - stairs)}'.cased, style: T.captionSemi.copyWith(color: c.link)),
            ]),
          ),
          if (!shape.isEmpty && context.motionEnabled)
            Semantics(container: true, child: Tap(
              label: _touring ? 'Остановить показ' : 'Показать путь',
              onTap: () {
                if (_touring) return _map.currentState?.endTour();
                setState(() => _leg = null);
                _rest();
                WidgetsBinding.instance.addPostFrameCallback((_) => _map.currentState?.tour());
              },
              child: Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: _touring ? c.link : c.tint),
                child: AppIcon(_touring ? 'stop' : 'play', size: 20, color: _touring ? c.onLink : c.link),
              ),
            )),
        ]),
      ),
      if (ways.length == 2)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: SegmentedPill(
            options: [for (final way in ways) '${way == RouteSide.yard ? 'Двором' : 'Улицей'} ${sides[way]!.minutes} мин'],
            value: max(0, ways.indexOf(_by ?? doorSide(shape.doors.$1))),
            height: 38,
            onChanged: (i) => setState(() {
              _by = ways[i];
              _leg = null;
            }),
          ),
        ),
      if (steps.isEmpty)
        FlowSteps(steps: [
          FlowStep(title: 'Выйти из корпуса ${from.building}', detail: from.room == null ? '' : 'Кабинет ${from.room}', done: true),
          FlowStep(title: 'Дойти до корпуса ${to.building}', detail: anyBuilding(to.building)?.address ?? ''),
        ])
      else ...[
        _TurnLine(icon: 'room', title: 'Выйти ${leaveBy(shape.doors.$1)}'.trim(), ),
        for (final (i, s) in steps.indexed)
          _TurnLine(
            icon: switch (s.turn) { Turn.start || Turn.straight => 'ahead', Turn.left => 'left', Turn.right => 'right', Turn.around => 'around', Turn.inside => 'inside' },
            title: s.title,
            detail: s.detail,
            selected: _leg == i,
            onTap: () {
              setState(() => _leg = _leg == i ? null : i);
              _rest();
            },
          ),
        _TurnLine(icon: 'pin', title: 'Войти ${enterBy(shape.doors.$2)}'.trim(), strong: true),
      ],
      if (to.room != null) _TurnLine(icon: 'chart', title: _climb(to.room!), detail: roomNote(to.room!)),
    ];
  }

  String _climb(String room) {
    final floor = floorOf(room);
    return floor == null ? 'Найти кабинет $room' : (floor == 0 ? 'Цокольный этаж, $room' : 'Подняться на $floor этаж, $room').replaceFirst('Подняться на 1 этаж', '1 этаж');
  }
}

class _TurnLine extends StatelessWidget {
  const _TurnLine({required this.icon, required this.title, this.detail = '', this.selected = false, this.strong = false, this.onTap});
  final String icon;
  final String title;
  final String detail;
  final bool selected;
  final bool strong;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final line = Container(
      constraints: const BoxConstraints(minHeight: 48),
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: selected ? c.tint : null, borderRadius: rounded(14)),
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: strong || selected ? c.link : c.tint),
          child: AppIcon(icon, size: 17, color: strong || selected ? c.onLink : c.link),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.subject.copyWith(color: c.text)),
            if (detail.isNotEmpty) Text(detail, style: T.caption.copyWith(color: c.muted)),
          ]),
        ),
      ]),
    );
    return onTap == null ? Semantics(container: true, child: line) : Tap(label: detail.isEmpty ? title : '$title, $detail', onTap: onTap!, child: line);
  }
}

class _FloorRow extends StatefulWidget {
  const _FloorRow({required this.floors, required this.value, required this.onChanged});
  final List<int> floors;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  State<_FloorRow> createState() => _FloorRowState();
}

class _FloorRowState extends State<_FloorRow> {
  final GlobalKey _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_FloorRow old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _chosen.currentContext;
        final box = at?.findRenderObject();
        if (at == null || box == null) return;
        final row = Scrollable.of(at).position;
        final viewport = RenderAbstractViewport.of(box);
        row.jumpTo(viewport.getOffsetToReveal(box, 0.5).offset.clamp(0.0, row.maxScrollExtent));
      });

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SizedBox(
      height: 44,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(right: 16),
        child: Row(children: [
        for (final f in <int?>[null, ...widget.floors])
          Padding(
            key: f == widget.value ? _chosen : null,
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              selected: f == widget.value,
              child: Tap(
                label: f == null ? 'Весь корпус' : floorTitle(f),
                onTap: () => widget.onChanged(f),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: f == widget.value ? c.segmentOn : c.background, borderRadius: rounded(12)),
                  child: Text(f == null ? 'Весь корпус'.cased : (f == 0 ? 'Цоколь'.cased : '$f'), style: T.subject.copyWith(color: f == widget.value ? c.segmentOnText : c.text)),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _End extends StatelessWidget {
  const _End({required this.label, required this.spot, required this.onTap, this.filled = false});
  final String label;
  final Spot? spot;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Tap(
      label: '$label: ${spot?.title ?? 'не выбрано'}',
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: c.background, borderRadius: rounded(14)),
        child: Row(children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: filled ? c.link : null, border: Border.all(color: c.link, width: 3))),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              spot == null ? label : (spot!.room == null ? spot!.title : '${spot!.room}, ${buildingName(spot!.building).toLowerCase()}'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.subject.copyWith(color: spot == null ? c.muted : c.text),
            ),
          ),
        ]),
      ),
    );
  }
}

class _MapButtons extends StatelessWidget {
  const _MapButtons({required this.camera, required this.map});
  final MapCamera camera;
  final GlobalKey<CampusMapState> map;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    Widget button(String label, VoidCallback run, Widget child) => Tap(label: label, onTap: run, child: SizedBox(width: 44, height: 44, child: Center(child: child)));
    Widget icon(String name) => AppIcon(name, size: 20, color: c.text);
    Widget plate(List<Widget> children) => Container(
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.1), blurRadius: 12, offset: const Offset(0, 2))]),
          child: Column(children: children),
        );
    return Column(children: [
      plate([
        button('Приблизить', () => map.currentState?.zoom(1.8), icon('plus')),
        button('Отдалить', () => map.currentState?.zoom(1 / 1.8), icon('minus')),
        button('Показать целиком', () => map.currentState?.focus(), icon('fit')),
      ]),
      const SizedBox(height: 8),
      Derived<(bool, int)>(
        listenable: camera,
        read: () => (camera.pitch > 0.1, (camera.bearing * 180 / pi).round()),
        builder: (context, look) => plate([
          button(look.$1 ? 'Плоская карта' : 'Объёмная карта', () => map.currentState?.lean(), ExcludeSemantics(child: Text(look.$1 ? '2D' : '3D', textScaler: TextScaler.noScaling, style: T.captionSemi.copyWith(color: c.text)))),
          button('Повернуть на север', () => map.currentState?.north(), Transform.rotate(angle: look.$2 * pi / 180, child: CustomPaint(size: const Size(10, 24), painter: _Needle(c.danger, c.muted)))),
        ]),
      ),
    ]);
  }
}

class _Needle extends CustomPainter {
  const _Needle(this.north, this.south);
  final Color north;
  final Color south;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, m = size.height / 2;
    canvas.drawPath(Path()..addPolygon([Offset(w / 2, 0), Offset(w, m), Offset(0, m)], true), Paint()..color = north);
    canvas.drawPath(Path()..addPolygon([Offset(w / 2, size.height), Offset(w, m), Offset(0, m)], true), Paint()..color = south);
  }

  @override
  bool shouldRepaint(_Needle old) => old.north != north || old.south != south;
}
