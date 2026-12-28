import 'dart:math';
import 'dart:ui' show Offset, Rect;

import 'campus.dart';
import 'campus_map_data.dart';
import 'campus_places.dart';

const _lat = 48.0141;
const _lon = 37.7999;
const _ky = 111320.0;
final double _kx = _ky * cos(48 * pi / 180);

Offset toMeters(LngLat p) => Offset((p.$1 - _lon) * _kx, (_lat - p.$2) * _ky);

List<Offset> decodeLine(String text) {
  final out = <Offset>[];
  var x = 0, y = 0;
  for (final pair in text.split(' ')) {
    final comma = pair.indexOf(',');
    x += int.parse(pair.substring(0, comma));
    y += int.parse(pair.substring(comma + 1));
    out.add(Offset(x / 2, y / 2));
  }
  return out;
}

Rect boundsOf(Iterable<Offset> points) {
  var left = double.infinity, top = double.infinity, right = double.negativeInfinity, bottom = double.negativeInfinity;
  for (final p in points) {
    left = min(left, p.dx);
    top = min(top, p.dy);
    right = max(right, p.dx);
    bottom = max(bottom, p.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

bool inside(Offset p, List<Offset> shape) {
  var hit = false;
  for (var i = 0, j = shape.length - 1; i < shape.length; j = i++) {
    final a = shape[i], b = shape[j];
    if ((a.dy > p.dy) != (b.dy > p.dy) && p.dx < (b.dx - a.dx) * (p.dy - a.dy) / (b.dy - a.dy) + a.dx) hit = !hit;
  }
  return hit;
}

Offset _middle(List<Offset> shape) {
  var area = 0.0, x = 0.0, y = 0.0;
  final o = shape.first;
  for (var i = 0; i < shape.length; i++) {
    final a = shape[i] - o, b = shape[(i + 1) % shape.length] - o;
    final cross = a.dx * b.dy - b.dx * a.dy;
    area += cross;
    x += (a.dx + b.dx) * cross;
    y += (a.dy + b.dy) * cross;
  }
  final center = area == 0 ? boundsOf(shape).center : o + Offset(x / (3 * area), y / (3 * area));
  if (inside(center, shape)) return center;
  final box = boundsOf(shape);
  var best = shape.first;
  var distance = double.infinity;
  for (var i = 1; i < 24; i++) {
    for (var j = 1; j < 24; j++) {
      final p = Offset(box.left + box.width * i / 24, box.top + box.height * j / 24);
      final d = (p - center).distance;
      if (d < distance && inside(p, shape)) {
        best = p;
        distance = d;
      }
    }
  }
  return best;
}

final Map<String, List<Offset>> campusShapes = {for (final e in mapCampus.entries) e.key: decodeLine(e.value)};
final Map<String, Offset> campusCenters = {for (final e in campusShapes.entries) e.key: _middle(e.value)};
final List<(String, List<Offset>)> extraShapes = [for (final (name, _, line) in mapExtra) (name, decodeLine(line))];

final Rect mainCampus = boundsOf([for (final e in campusShapes.entries) if (e.key != '11') ...e.value]);
final Rect farCampus = boundsOf([...campusShapes['11']!, for (final (_, shape) in extraShapes) if (shape.first.dy < 600) ...shape]);

double turned(double angle) => angle - 2 * pi * ((angle + pi) / (2 * pi)).floorToDouble();

class Projection {
  Projection(this.bearing, this.pitch)
      : _cos = cos(bearing),
        _sin = sin(bearing),
        lean = cos(pitch),
        lift = sin(pitch);
  final double bearing;
  final double pitch;
  final double _cos;
  final double _sin;
  final double lean;
  final double lift;

  Offset flat(Offset p, [double z = 0]) => Offset(p.dx * _cos - p.dy * _sin, (p.dx * _sin + p.dy * _cos) * lean - z * lift);

  Offset world(Offset p, [double z = 0]) {
    final y = (p.dy + z * lift) / lean;
    return Offset(p.dx * _cos + y * _sin, y * _cos - p.dx * _sin);
  }

  List<double> get matrix => [_cos, _sin * lean, 0, 0, -_sin, _cos * lean, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
}

double _area(List<Offset> shape) {
  var sum = 0.0;
  for (var i = 0; i < shape.length; i++) {
    final a = shape[i], b = shape[(i + 1) % shape.length];
    sum += a.dx * b.dy - b.dx * a.dy;
  }
  return sum / 2;
}

List<Offset> ringOf(List<Offset> shape) {
  final ring = <Offset>[];
  for (final p in shape) {
    if (ring.isEmpty || (ring.last - p).distance > 0.01) ring.add(p);
  }
  while (ring.length > 1 && (ring.first - ring.last).distance <= 0.01) {
    ring.removeLast();
  }
  return _area(ring) < 0 ? ring.reversed.toList() : ring;
}

List<int> triangulate(List<Offset> ring) {
  final left = [for (var i = 0; i < ring.length; i++) i];
  final out = <int>[];
  double cross(Offset a, Offset b, Offset c) => (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);
  while (left.length > 3) {
    var cut = -1;
    for (var i = 0; i < left.length && cut < 0; i++) {
      final a = ring[left[(i - 1 + left.length) % left.length]], b = ring[left[i]], c = ring[left[(i + 1) % left.length]];
      if (cross(a, b, c) <= 0) continue;
      final blocked = left.any((k) {
        final p = ring[k];
        return p != a && p != b && p != c && cross(a, b, p) >= 0 && cross(b, c, p) >= 0 && cross(c, a, p) >= 0;
      });
      if (!blocked) cut = i;
    }
    if (cut < 0) cut = 0;
    out.addAll([left[(cut - 1 + left.length) % left.length], left[cut], left[(cut + 1) % left.length]]);
    left.removeAt(cut);
  }
  if (left.length == 3) out.addAll(left);
  return out;
}

const double floorHeight = 4.4;

class Block {
  Block(List<Offset> shape, this.height, {this.id})
      : ring = ringOf(shape),
        center = boundsOf(shape).center;
  final String? id;
  final List<Offset> ring;
  final double height;
  final Offset center;
  late final List<int> faces = triangulate(ring);
}

final Map<String, int> campusFloors = {
  for (final id in campusShapes.keys) id: [mapFloors[id] ?? 1, for (final room in roomsOf(id)) floorOf(room) ?? 1].reduce(max),
};

double heightOf(String id) => (campusFloors[id] ?? 1) * floorHeight;

double floorBase(int floor) => max(0, floor - 1) * floorHeight;

final List<Block> campusBlocks = () {
  final heights = mapHeights.split(' ').map(int.parse).toList();
  double tall(int levels) => levels == 0 ? 5 : levels * 3.4;
  return [
    for (final (i, line) in mapBlocks.split(';').indexed) Block(decodeLine(line), tall(heights[i])),
    for (final (_, levels, line) in mapExtra) Block(decodeLine(line), tall(levels)),
    for (final e in campusShapes.entries) Block(e.value, heightOf(e.key), id: e.key),
  ];
}();

String? buildingUnder(Offset flat, Projection view, {double reach = 0}) {
  String? best;
  var front = double.negativeInfinity;
  for (final e in campusShapes.entries) {
    final depth = view.flat(campusCenters[e.key]!).dy;
    if (depth <= front) continue;
    final tall = heightOf(e.key);
    for (var z = 0.0; z <= tall; z += 2.2) {
      if (!inside(view.world(flat, z), e.value)) continue;
      best = e.key;
      front = depth;
      break;
    }
  }
  return best ?? buildingAt(view.world(flat), reach: reach);
}

String? buildingAt(Offset point, {double reach = 0}) {
  for (final e in campusShapes.entries) {
    if (inside(point, e.value)) return e.key;
  }
  String? best;
  var distance = reach;
  for (final e in campusCenters.entries) {
    final d = (e.value - point).distance;
    if (d <= distance) {
      best = e.key;
      distance = d;
    }
  }
  return best;
}

List<Offset> routeLine(String from, String to) => [for (final p in campusPathRoute(from, to)?.coordinates ?? const <LngLat>[]) toMeters(p)];

final List<Offset> campusDoors = [
  for (final id in campusShapes.keys)
    for (final node in campusEntrances(id)) toMeters(campusPathNodes[node]!),
];

String pinsText(Map<String, Offset> pins) => (['Кабинеты на карте «Мой ДонНТУ»', for (final e in pins.entries) '${e.key} ${e.value.dx.toStringAsFixed(1)} ${e.value.dy.toStringAsFixed(1)}']).join('\n');

Map<String, Offset> parsePins(String text) {
  final out = <String, Offset>{};
  for (final m in RegExp(r'^\s*((\d{1,2})\.\d{3}[а-я]*)\s+(\d{1,4}(?:\.\d+)?)\s+(\d{1,4}(?:\.\d+)?)\s*$', multiLine: true).allMatches(text)) {
    final shape = campusShapes[m[2]!];
    final at = Offset(double.parse(m[3]!), double.parse(m[4]!));
    if (shape != null && floorOf(m[1]!) != null && inside(at, shape)) out[m[1]!] = at;
  }
  return out;
}
