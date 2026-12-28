import 'package:flutter/material.dart';

import '../data/specs.dart';
import '../domain/campus.dart';
import '../domain/campus_map.dart';
import '../domain/campus_places.dart';
import '../domain/campus_route.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'campus_map.dart';
import 'common.dart';
import 'derived.dart';
import 'flow_page.dart';
import 'icons.dart';
import 'motion.dart';
import 'not_found.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'theme.dart';
import 'type_settings.dart';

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
  _Side? _side;
  bool _searching = false;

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

  void _choose(Spot spot) {
    final side = _side;
    _closeSearch();
    setState(() {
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
    });
    _rest();
  }

  void _route(Spot? from, Spot? to) {
    setState(() {
      _from = from;
      _to = to;
      _picked = null;
    });
    _rest();
  }

  void _clear() {
    setState(() {
      _from = null;
      _to = null;
      _picked = null;
      _side = null;
    });
    _rest();
  }

  void _rest() {
    if (!_sheet.isAttached) return;
    _sheet.animateTo(_height, duration: context.motionEnabled ? Motion.page : const Duration(milliseconds: 1), curve: Motion.enter);
  }

  void _pickSide(_Side side) {
    setState(() {
      _side = side;
      _searching = true;
    });
    _field.requestFocus();
  }

  static const double _height = 0.42;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final safe = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: !_searching && !_routing && _picked == null,
      onPopInvokedWithResult: (done, _) {
        if (done) return;
        _searching ? _closeSearch() : _clear();
      },
      child: Scaffold(
        backgroundColor: c.background,
        resizeToAvoidBottomInset: false,
        body: LayoutBuilder(builder: (context, box) {
          final bottom = box.maxHeight * _height;
          return Stack(children: [
            Positioned.fill(
              child: CampusMap(
                key: _map,
                camera: _camera,
                selected: _picked?.building,
                from: _from?.building == _to?.building ? null : _from?.building,
                to: _to?.building,
                padding: EdgeInsets.fromLTRB(28, safe.top + 84, 28, bottom + 16),
                onTap: (id) {
                  if (id == null) return;
                  if (_from == null && _to != null && _to!.building != id) return _route(Spot(id), _to);
                  _choose(Spot(id));
                },
              ),
            ),
            Positioned(left: 18, top: safe.top + 66, child: IgnorePointer(child: Text('© OpenStreetMap', style: T.micro.copyWith(color: c.muted)))),
            Positioned(
              right: 12,
              top: safe.top + 72,
              child: _MapButtons(onPlus: () => _map.currentState?.zoom(1.8), onMinus: () => _map.currentState?.zoom(1 / 1.8), onFit: () => _map.currentState?.focus()),
            ),
            DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _height,
              minChildSize: 0.16,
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
                    listenable: Listenable.merge([context.app.model, context.app.clock]),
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
            if (_searching) Positioned.fill(child: ColoredBox(color: c.background, child: Padding(padding: EdgeInsets.only(top: safe.top + 68, bottom: MediaQuery.viewInsetsOf(context).bottom), child: _results(context)))),
            Positioned(left: 12, right: 12, top: safe.top + 8, child: _bar(context)),
          ]);
        }),
      ),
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
    final walk = nextWalk(context);
    final moves = walk == null ? const <Transfer>[] : transfersOf(walk.day);
    return [
      if (walk != null)
        NextStrip(
          label: '${walk.today ? 'Следующая пара' : 'Ближайшая пара'} в ${shortTime(walk.lesson.bell.start)}',
          title: '${walk.to.title}, ${walk.lesson.lesson.subject}',
          value: _walkText(walk.from, walk.to),
          onTap: () => walk.from == null || walk.from!.building == walk.to.building ? _choose(walk.to) : _route(walk.from, walk.to),
        ),
      if (walk != null && moves.isNotEmpty) ...[
        FlowHead(walk.today ? 'Переходы сегодня' : 'Переходы в этот день'),
        for (final m in moves)
          FlowLine(
            icon: 'walk',
            title: '${m.from.title} → ${m.to.title}',
            detail: [minutesToTime(m.start), if (m.minutes != null) '${m.minutes} мин пешком', m.late ? 'перемена ${m.pause} мин, можно не успеть' : 'перемена ${m.pause} мин'].join(', '),
            onTap: () => _route(m.from, m.to),
          ),
      ],
      const FlowHead('Корпуса'),
      for (final b in allBuildings)
        FlowLine(
          lead: _Mark(b.id),
          title: b.address ?? '',
          detail: _roomCount(b.id),
          onTap: () => _choose(Spot(b.id)),
        ),
      const FlowRule(),
      const FlowHead('Рядом'),
      FlowLine(icon: 'food', title: 'Столовая и буфеты', onTap: () => context.open('food')),
      FlowLine(icon: 'knowledge', title: 'Библиотека', detail: 'Корпус 2, 1 этаж', onTap: () => _choose(const Spot('2', room: '2.134'))),
      FlowLine(icon: 'room', title: 'Свободные аудитории', onTap: () => context.open('rooms')),
      for (final (name, shape) in extraShapes)
        if (name != 'Общежитие') FlowLine(icon: 'pin', title: name, chevron: false, onTap: () => _map.currentState?.fit(boundsOf(shape).inflate(60))),
    ];
  }

  String _roomCount(String id) {
    final n = roomsOf(id).length;
    return '$n ${plural(n, 'кабинет', 'кабинета', 'кабинетов')}';
  }

  String _walkText(Spot? from, Spot to) {
    if (from == null) return spotDetail(to);
    if (from.building == to.building) return 'Тот же корпус, ${spotDetail(to)}'.replaceFirst('${buildingName(to.building)}, ', '');
    final walk = campusPathWalk(from.building, to.building);
    return walk == null ? spotDetail(to) : '${walk.minutes} мин пешком из корпуса ${from.building}';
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
          Tap(label: 'Закрыть', onTap: _clear, child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('close', size: 20, color: c.muted)))),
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
      const SizedBox(height: 8),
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
      if (room != null) FlowLine(icon: 'campus', title: 'Все кабинеты корпуса ${spot.building}', onTap: () => context.open('building', {'id': spot.building})),
    ];
  }

  List<Widget> _routeSheet(BuildContext context) {
    final c = context.pal;
    final from = _from, to = _to;
    final summary = routeSummary(RouteEnds(from: from?.building, to: to?.building));
    final walk = nextWalk(context);
    final link = routeLink(RouteEnds(from: from?.building, to: to?.building));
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
        RouteWalk() => [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${summary.minutes} мин', style: T.display.copyWith(color: c.text, fontSize: 28, height: 1.2)),
                const SizedBox(width: 10),
                Expanded(child: Text(summary.meters < 1000 ? '${summary.meters} м' : '${(summary.meters / 1000).toStringAsFixed(1).replaceFirst('.', ',')} км', style: T.body.copyWith(color: c.muted))),
                if (lesson != null) Text('выйти до ${minutesToTime(lesson.bell.startMinutes - summary.minutes)}'.cased, style: T.captionSemi.copyWith(color: c.link)),
              ]),
            ),
            FlowSteps(steps: [
              FlowStep(title: 'Выйти из корпуса ${from!.building}', detail: from.room == null ? '' : 'Кабинет ${from.room}', done: true),
              FlowStep(title: 'Дойти до корпуса ${to!.building}', detail: anyBuilding(to.building)?.address ?? ''),
              if (to.room != null) FlowStep(title: _climb(to.room!), detail: roomNote(to.room!)),
            ]),
          ],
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

  String _climb(String room) {
    final floor = floorOf(room);
    return floor == null ? 'Найти кабинет $room' : (floor == 0 ? 'Цокольный этаж, $room' : 'Подняться на $floor этаж, $room').replaceFirst('Подняться на 1 этаж', '1 этаж');
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.tint, borderRadius: rounded(10)),
      child: FittedBox(child: Text(text, style: T.heading.copyWith(color: c.link))),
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
  const _MapButtons({required this.onPlus, required this.onMinus, required this.onFit});
  final VoidCallback onPlus;
  final VoidCallback onMinus;
  final VoidCallback onFit;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    Widget button(String icon, String label, VoidCallback run) => Tap(label: label, onTap: run, child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(icon, size: 20, color: c.text))));
    return Container(
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.1), blurRadius: 12, offset: const Offset(0, 2))]),
      child: Column(children: [button('plus', 'Приблизить', onPlus), button('minus', 'Отдалить', onMinus), button('fit', 'Показать целиком', onFit)]),
    );
  }
}
