import 'dart:math';
import 'dart:ui' show Offset, Rect;

import 'campus.dart';
import 'campus_map_data.dart';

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
final List<(String, List<Offset>)> extraShapes = [for (final (name, line) in mapExtra) (name, decodeLine(line))];

final Rect mainCampus = boundsOf([for (final e in campusShapes.entries) if (e.key != '11') ...e.value]);
final Rect farCampus = boundsOf([...campusShapes['11']!, for (final (_, shape) in extraShapes) if (shape.first.dy < 600) ...shape]);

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
