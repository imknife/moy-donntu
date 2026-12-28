import 'dart:math';
import 'dart:ui' show Offset;

import 'campus.dart';
import 'campus_rooms_data.dart';
import 'schedule.dart';
import 'models.dart';

const siteBuildings = <CampusBuilding>[
  CampusBuilding(id: '6', title: 'Корпус 6', mark: '6', site: 'dzerzhinskogo', address: 'просп. Дзержинского, 1', rooms: true),
];

final List<CampusBuilding> allBuildings = [
  for (final b in campusBuildings) if (b.rooms) b,
  ...siteBuildings,
]..sort((a, b) => int.parse(a.id).compareTo(int.parse(b.id)));

CampusBuilding? anyBuilding(Object? id) {
  for (final b in allBuildings) {
    if (b.id == '$id') return b;
  }
  return null;
}

String buildingName(String id) => 'Корпус $id';

class Spot {
  const Spot(this.building, {this.room});
  final String building;
  final String? room;

  String get title => room ?? buildingName(building);

  static Spot? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final dot = raw.indexOf('.');
    final id = dot < 0 ? raw : raw.substring(0, dot);
    return anyBuilding(id) == null ? null : Spot(id, room: dot < 0 ? null : raw);
  }

  @override
  bool operator ==(Object other) => other is Spot && other.building == building && other.room == room;

  @override
  int get hashCode => Object.hash(building, room);
}

Spot? spotOf(Lesson lesson) {
  final building = buildingOf(lesson);
  if (anyBuilding(building) == null) return null;
  final room = lesson.rooms.where((r) => r.building == building && !r.placeholder).first.label;
  return Spot('$building', room: room.startsWith('$building.') ? room : null);
}

class Transfer {
  const Transfer(this.from, this.to, this.start, this.end, this.minutes);
  final Spot from;
  final Spot to;
  final int start;
  final int end;
  final int? minutes;

  int get pause => end - start;
  bool get late => minutes != null && minutes! > pause;
}

List<Transfer> transfersOf(List<DayLesson> items) {
  final out = <Transfer>[];
  for (var i = 1; i < items.length; i++) {
    final from = spotOf(items[i - 1].lesson), to = spotOf(items[i].lesson);
    if (from == null || to == null || from.building == to.building || items[i].bell.startMinutes <= items[i - 1].bell.endMinutes) continue;
    out.add(Transfer(from, to, items[i - 1].bell.endMinutes, items[i].bell.startMinutes, campusPathWalk(from.building, to.building)?.minutes));
  }
  return out;
}

int walkedMeters(List<DayLesson> items) => [
      for (final t in transfersOf([...items]..sort((a, b) => a.bell.startMinutes.compareTo(b.bell.startMinutes)))) campusPathWalk(t.from.building, t.to.building)?.meters ?? 0,
    ].fold(0, (a, b) => a + b);

String kilometers(int meters) => meters < 1000 ? '$meters\u00a0м' : '${(meters / 1000).toStringAsFixed(meters < 100000 ? 1 : 0).replaceFirst('.', ',')}\u00a0км';

enum OfficeKind { faculty, chair, service }

class Office {
  const Office(this.kind, this.name, this.rooms);
  final OfficeKind kind;
  final String name;
  final List<String> rooms;

  String get building => rooms.first.split('.').first;
  String get title => kind == OfficeKind.chair ? 'Кафедра «$name»' : name;
}

final List<Office> offices = [
  for (final (kind, name, rooms) in campusOffices)
    Office(switch (kind) { 'д' => OfficeKind.faculty, 'к' => OfficeKind.chair, _ => OfficeKind.service }, name, rooms.split(' ')),
];

final Map<String, String> _kinds = {
  for (final e in roomKinds.entries)
    for (final room in e.value.split(' ')) room: e.key,
};

String? roomKind(String room) => _kinds[room];

List<Office> officesIn(String room) => [for (final o in offices) if (o.rooms.contains(room)) o];

List<Office> officesOf(String building) => [for (final o in offices) if (o.building == building) o];

enum RoomGroup { study, lab, computer, office }

const roomGroupNames = {RoomGroup.study: 'Аудитории', RoomGroup.lab: 'Лаборатории', RoomGroup.computer: 'Компьютерные', RoomGroup.office: 'Кафедры и службы'};

RoomGroup roomGroup(String room) {
  final kind = roomKind(room);
  if (kind == null) return officesIn(room).isEmpty ? RoomGroup.study : RoomGroup.office;
  if (kind.startsWith('Компьютерный') || kind.startsWith('Класс')) return RoomGroup.computer;
  if (kind.toLowerCase().contains('лаборатор') || kind == 'Мастерская' || kind == 'Стендовая' || kind.startsWith('Взрывная')) return RoomGroup.lab;
  return RoomGroup.study;
}

const _fourth = {'4.001': 1, '4.002': 1, '4.003': 1, '4.003а': 1, '4.004а': 1, '4.004ш': 1, '4.008': 1, '4.027': 3, '4.027а': 3};

int? floorOf(String room) {
  if (room.startsWith('4.')) return _fourth[room];
  final m = RegExp(r'^\d{1,2}\.(\d)\d{2}').firstMatch(room);
  return m == null ? null : int.parse(m[1]!);
}

int stairsTime(int? from, int? to) {
  final steps = max(0, (from ?? 1) - 1) + max(0, (to ?? 1) - 1);
  return (steps * 0.4).ceil();
}

String floorTitle(int? floor) => switch (floor) {
      null => 'Этаж не указан',
      0 => 'Цокольный этаж',
      _ => '$floor этаж',
    };

int compareRooms(String a, String b) {
  final x = RegExp(r'\d+').allMatches(a).map((m) => int.parse(m[0]!)).toList();
  final y = RegExp(r'\d+').allMatches(b).map((m) => int.parse(m[0]!)).toList();
  for (var i = 0; i < min(x.length, y.length); i++) {
    if (x[i] != y[i]) return x[i].compareTo(y[i]);
  }
  return a.compareTo(b);
}

Set<String> roomsOf(String building, [Iterable<String> extra = const []]) => {
      for (final room in [..._kinds.keys, for (final o in offices) ...o.rooms, ...extra])
        if (room.startsWith('$building.')) room,
    };

List<(int?, List<String>)> floorsOf(Iterable<String> rooms) {
  final floors = <int?, List<String>>{};
  for (final room in rooms) {
    (floors[floorOf(room)] ??= []).add(room);
  }
  for (final list in floors.values) {
    list.sort(compareRooms);
  }
  final keys = floors.keys.toList()..sort((a, b) => (b ?? -1).compareTo(a ?? -1));
  return [for (final k in keys) (k, floors[k]!)];
}

class PlaceHit {
  const PlaceHit(this.spot, this.title, this.detail, this.icon, {this.route});
  final Spot spot;
  final String title;
  final String detail;
  final String icon;
  final String? route;
}

String spotDetail(Spot spot) {
  if (spot.room == null) return anyBuilding(spot.building)?.address ?? '';
  final floor = floorOf(spot.room!);
  return [buildingName(spot.building), if (floor != null) floorTitle(floor).toLowerCase()].join(', ');
}

String _fold(String text) => text.toLowerCase().replaceAll('ё', 'е').replaceAll(RegExp(r'[«»",.]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

List<PlaceHit> searchPlaces(String query, {Iterable<String> extraRooms = const [], int limit = 30}) {
  final text = query.trim().toLowerCase().replaceAll(',', '.');
  if (text.isEmpty) return const [];
  final hits = <PlaceHit>[];
  final number = text.replaceFirst(RegExp(r'^(ауд\w*\.?|каб\w*\.?|корпус|корп\.?)\s*'), '');
  if (RegExp(r'^\d').hasMatch(number)) {
    final building = anyBuilding(number);
    if (building != null) hits.add(PlaceHit(Spot(building.id), buildingName(building.id), building.address ?? '', 'campus'));
    final rooms = {for (final b in allBuildings) ...roomsOf(b.id, extraRooms)}.where((r) => r.startsWith(number) || (number.length >= 3 && !number.contains('.') && r.split('.').last.startsWith(number))).toList()..sort(compareRooms);
    for (final room in rooms) {
      final spot = Spot(room.split('.').first, room: room);
      hits.add(PlaceHit(spot, room, [spotDetail(spot), ?_roomNote(room)].join(' · '), 'room'));
    }
    return hits.take(limit).toList();
  }
  final words = _fold(text).split(' ').where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  bool fits(String value) => words.every(_fold(value).contains);
  for (final f in foodPlaces) {
    if (fits('${f.title} столовая буфет еда поесть обед')) hits.add(PlaceHit(Spot(f.building), f.title, buildingName(f.building), 'food', route: 'food'));
  }
  for (final b in allBuildings) {
    if (fits('корпус ${b.id} ${b.title} ${b.address ?? ''}')) hits.add(PlaceHit(Spot(b.id), buildingName(b.id), b.address ?? '', 'campus'));
  }
  for (final o in offices) {
    final extra = switch (o.kind) { OfficeKind.faculty => 'деканат ${_abbreviation(o.name)}', OfficeKind.chair => 'кафедра', OfficeKind.service => '' };
    if (fits('${o.name} $extra')) hits.add(PlaceHit(Spot(o.building, room: o.rooms.first), o.title, '${o.rooms.join(', ')} · ${spotDetail(Spot(o.building, room: o.rooms.first))}', o.kind == OfficeKind.chair ? 'teacher' : 'info'));
  }
  for (final e in roomKinds.entries) {
    final rooms = e.value.split(' ');
    if (rooms.length <= 8 && fits(e.key)) {
      for (final room in rooms) {
        hits.add(PlaceHit(Spot(room.split('.').first, room: room), e.key, '$room · ${spotDetail(Spot(room.split('.').first, room: room))}', 'room'));
      }
    }
  }
  return hits.take(limit).toList();
}

String _abbreviation(String name) => switch (name) {
      'Горный факультет' => 'гф',
      'Инженерно-экономический факультет' => 'иэф',
      'Факультет интегрированных и мехатронных производств' => 'фимп',
      'Факультет компьютерных информационных технологий и автоматики' => 'фкита',
      'Факультет интеллектуальных систем и программирования' => 'фисп исп',
      'Факультет информационных систем и технологий' => 'фист ист',
      'Факультет недропользования и наук о Земле' => 'фннз',
      'Факультет металлургии и теплоэнергетики' => 'фмт',
      'Факультет интеллектуальной электроэнергетики и робототехники' => 'фиэр',
      'Многофункциональный центр заочного обучения' => 'мфцзо',
      _ => '',
    };

String? _roomNote(String room) => officesIn(room).firstOrNull?.title ?? roomKind(room);

String roomNote(String room) => _roomNote(room) ?? 'Аудитория';

class FoodPlace {
  const FoodPlace(this.title, this.building, this.seats);
  final String title;
  final String building;
  final int seats;
}

const foodPlaces = [
  FoodPlace('Столовая', '8', 72),
  FoodPlace('Столовая', '11', 365),
  FoodPlace('Кафе столовой', '11', 75),
  FoodPlace('Буфет', '9', 100),
  FoodPlace('Буфет', '5', 40),
  FoodPlace('Буфет', '1', 36),
  FoodPlace('Буфет', '6', 36),
];

const canteenMenu = <(String, List<String>)>[
  ('Первое', ['Борщ', 'Рассольник', 'Солянка', 'Суп с фрикадельками', 'Суп-лапша', 'Гороховый суп']),
  ('Второе', ['Котлета куриная', 'Тефтели в соусе', 'Голубцы ленивые', 'Биток с яйцом', 'Биток в луковом соусе']),
  ('Гарнир', ['Картофельное пюре', 'Плов', 'Капуста тушёная', 'Картофель с овощами', 'Гречка', 'Макароны', 'Рис с овощами']),
  ('Салаты', ['Из свежей капусты', 'Винегрет', 'Мясной', 'Крабовый', 'Икра свекольная']),
  ('Выпечка', ['Пицца', 'Сосиска в тесте', 'Котлета в тесте', 'Пирожок с яблоками']),
  ('Напитки', ['Чай', 'Кофе', 'Компот', 'Сок']),
];

const knownPrices = {'Пицца': 100};

class CampusNotes {
  const CampusNotes({this.plans = const {}, this.prices = const {}, this.pins = const {}});
  final Map<String, Offset> pins;
  final Map<String, String> plans;
  final Map<String, int> prices;

  int? price(String dish) => prices[dish] ?? knownPrices[dish];

  static String planKey(String building, int? floor) => '$building/${floor ?? '-'}';

  CampusNotes withPlan(String key, String? path) => CampusNotes(plans: path == null ? ({...plans}..remove(key)) : {...plans, key: path}, prices: prices, pins: pins);

  CampusNotes withPin(String room, Offset? at) => CampusNotes(plans: plans, prices: prices, pins: at == null ? ({...pins}..remove(room)) : {...pins, room: at});

  CampusNotes withPins(Map<String, Offset> more) => CampusNotes(plans: plans, prices: prices, pins: {...pins, ...more});

  Map<String, Offset> pinsOf(String building, int floor) => {for (final e in pins.entries) if (e.key.startsWith('$building.') && floorOf(e.key) == floor) e.key: e.value};

  CampusNotes withPrice(String dish, int? price) => CampusNotes(plans: plans, pins: pins, prices: price == null ? ({...prices}..remove(dish)) : {...prices, dish: price});

  factory CampusNotes.fromJson(Map<String, dynamic> j) => CampusNotes(
        plans: ((j['plans'] as Map?) ?? const {}).cast<String, String>(),
        prices: {for (final e in ((j['prices'] as Map?) ?? const {}).entries) e.key as String: (e.value as num).toInt()},
        pins: {
          for (final e in ((j['pins'] as Map?) ?? const {}).entries)
            if (e.value case [final num x, final num y]) e.key as String: Offset(x.toDouble(), y.toDouble()),
        },
      );

  Map<String, dynamic> toJson() => {'plans': plans, 'prices': prices, if (pins.isNotEmpty) 'pins': {for (final e in pins.entries) e.key: [e.value.dx, e.value.dy]}};
}
