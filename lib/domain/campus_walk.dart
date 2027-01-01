import 'dart:math';
import 'dart:ui';

import 'campus.dart';
import 'campus_map.dart';
import 'campus_map_data.dart';

class RouteShape {
  const RouteShape(this.points, this.inside, this.doors, this.meters);
  final List<Offset> points;
  final Set<int> inside;
  final (String, String) doors;
  final int meters;

  static const none = RouteShape([], {}, ('', ''), 0);

  bool get isEmpty => points.length < 2;

  int get minutes => max(1, (meters / walkMetersPerMinute).ceil());
}

RouteShape routeShape(String? from, String? to, [RouteSide? side]) {
  if (from == null || to == null) return RouteShape.none;
  final route = (side == null ? null : campusPathRoute(from, to, side: side)) ?? campusPathRoute(from, to);
  if (route == null) return RouteShape.none;
  return RouteShape([for (final p in route.coordinates) toMeters(p)], route.inside, (route.nodes.first, route.nodes.last), route.meters);
}

Map<RouteSide, RouteShape> routeSides(String? from, String? to) {
  if (from == null || to == null) return const {};
  final found = {
    for (final side in RouteSide.values)
      if (campusPathRoute(from, to, side: side) != null) side: routeShape(from, to, side),
  };
  return found.length < 2 ? const {} : found;
}

const _out = {
  'e1': 'во двор',
  'e1s': 'на улицу Артёма',
  'e2': 'во двор',
  'e2s': 'на улицу Артёма',
  'e4': 'во двор',
  'e5w': 'через западный вход',
  'e5e': 'через восточный вход',
  'e8': 'во двор',
  'e8n': 'на проспект 25-летия РККА',
  'e9': 'во двор',
  'e9s': 'на Садовый проспект',
};

const _in = {
  'e1': 'со двора',
  'e1s': 'с улицы Артёма',
  'e2': 'со двора',
  'e2s': 'с улицы Артёма',
  'e4': 'со двора',
  'e5w': 'через западный вход',
  'e5e': 'через восточный вход',
  'e8': 'со двора',
  'e8n': 'с проспекта 25-летия РККА',
  'e9': 'со двора',
  'e9s': 'с Садового проспекта',
};

String leaveBy(String door) => _out[door] ?? '';

String enterBy(String door) => _in[door] ?? '';

String metersText(int meters) => meters < 1000 ? '$meters м' : '${(meters / 1000).toStringAsFixed(1).replaceFirst('.', ',')} км';

enum Turn { start, straight, left, right, around, inside }

class WalkStep {
  const WalkStep(this.turn, this.meters, this.line, [this.along = '']);
  final Turn turn;
  final int meters;
  final List<Offset> line;
  final String along;

  String get title => switch (turn) {
        Turn.start => 'Идти $_length',
        Turn.straight => 'Прямо $_length',
        Turn.left => 'Налево, $_length',
        Turn.right => 'Направо, $_length',
        Turn.around => 'Развернуться, $_length',
        Turn.inside => 'Насквозь через корпус $along',
      };

  String get detail => turn == Turn.inside || along.isEmpty ? '' : along[0].toUpperCase() + along.substring(1);

  String get _length => meters < 1000 ? '${max(5, (meters / 5).round() * 5)} м' : '${(meters / 1000).toStringAsFixed(1).replaceFirst('.', ',')} км';
}

double _length(List<Offset> line) => [for (var i = 1; i < line.length; i++) (line[i] - line[i - 1]).distance].fold(0, (a, b) => a + b);

double _gap(Offset p, Offset a, Offset b) {
  final d = b - a;
  final size = d.distanceSquared;
  final k = size == 0 ? 0.0 : (((p - a).dx * d.dx + (p - a).dy * d.dy) / size).clamp(0.0, 1.0);
  return (p - a - d * k).distance;
}

List<Offset> _simple(List<Offset> line, double slack) {
  if (line.length < 3) return line;
  var far = 0.0, at = 0;
  for (var i = 1; i < line.length - 1; i++) {
    final d = _gap(line[i], line.first, line.last);
    if (d > far) (far, at) = (d, i);
  }
  if (far < slack) return [line.first, line.last];
  return [..._simple(line.sublist(0, at + 1), slack).take(1000).toList()..removeLast(), ..._simple(line.sublist(at), slack)];
}

String _street(List<Offset> line) {
  var a = line.first, b = line[1];
  for (var i = 2; i < line.length; i++) {
    if ((line[i] - line[i - 1]).distance > (b - a).distance) (a, b) = (line[i - 1], line[i]);
  }
  final d = b - a;
  if (d.distance < 30) return '';
  final middle = Offset.lerp(a, b, 0.5)!;
  var best = '';
  var near = 24.0;
  for (final (name, x, y, angle) in mapStreets) {
    final way = Offset.fromDirection(angle * pi / 180);
    if ((way.dx * d.dx + way.dy * d.dy).abs() / d.distance < 0.96) continue;
    final gap = middle - Offset(x.toDouble(), y.toDouble());
    final aside = (gap.dx * way.dy - gap.dy * way.dx).abs();
    if (gap.distance > 420 || aside >= near) continue;
    near = aside;
    best = name;
  }
  return best;
}

String _past(List<Offset> line, Set<String> skip) {
  final seen = <String>[];
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1], b = line[i];
    final parts = max(1, ((b - a).distance / 6).ceil());
    for (var k = 0; k <= parts; k++) {
      final p = Offset.lerp(a, b, k / parts)!;
      for (final e in campusShapes.entries) {
        if (skip.contains(e.key) || seen.contains(e.key)) continue;
        for (var j = 0; j < e.value.length; j++) {
          if (_gap(p, e.value[j], e.value[(j + 1) % e.value.length]) < 13) {
            seen.add(e.key);
            break;
          }
        }
      }
    }
  }
  return seen.isEmpty ? '' : 'мимо ${seen.length == 1 ? 'корпуса' : 'корпусов'} ${seen.length == 1 ? seen.single : '${seen.sublist(0, seen.length - 1).join(', ')} и ${seen.last}'}';
}

String _along(List<Offset> line, Set<String> skip) {
  final street = _street(line);
  return street.isEmpty ? _past(line, skip) : alongStreet(street);
}

String alongStreet(String street) {
  final cut = street.indexOf(' ');
  final kind = street.substring(0, cut), name = street.substring(cut + 1);
  final road = [kind, 'у'].join();
  if (name.endsWith('ый') || name.endsWith('ий')) return 'по ${name.substring(0, name.length - 2)}ому $road';
  if (name.endsWith('ая')) return 'по ${name.substring(0, name.length - 2)}ой улице';
  return kind == 'улица' ? 'по улице $name' : 'по $road $name';
}

Offset _reach(List<Offset> line, double meters) {
  var left = meters;
  for (var i = 1; i < line.length; i++) {
    final d = (line[i] - line[i - 1]).distance;
    if (d >= left) return Offset.lerp(line[i - 1], line[i], left / d)!;
    left -= d;
  }
  return line.last;
}

double _into(List<Offset> line) => (_reach(line, 14) - line.first).direction;

double _outOf(List<Offset> line) => (line.last - _reach(line.reversed.toList(), 14)).direction;

List<List<Offset>> _legs(List<Offset> line) {
  final points = _simple(line, 8);
  final legs = <List<Offset>>[];
  for (var i = 1; i < points.length; i++) {
    final leg = [points[i - 1], points[i]];
    if (legs.isNotEmpty && (turned(_into(leg) - _outOf(legs.last)).abs() < 0.6 || _length(legs.last) < 12 && legs.length == 1 || _length(leg) < 12 && i == points.length - 1)) {
      legs.last.add(leg.last);
    } else {
      legs.add(leg);
    }
  }
  return legs;
}

List<WalkStep> walkSteps(RouteShape route, String from, String to) {
  if (route.isEmpty) return const [];
  final parts = <(List<Offset>, bool)>[];
  for (var i = 0; i + 1 < route.points.length; i++) {
    final inner = route.inside.contains(i);
    if (parts.isEmpty || parts.last.$2 != inner) parts.add(([route.points[i]], inner));
    parts.last.$1.add(route.points[i + 1]);
  }
  final steps = <WalkStep>[];
  double? heading;
  for (final (line, inner) in parts) {
    if (inner) {
      steps.add(WalkStep(Turn.inside, _length(line).round(), line, buildingAt(Offset.lerp(line.first, line.last, 0.5)!, reach: 60) ?? ''));
      heading = null;
      continue;
    }
    for (final leg in _legs(line)) {
      final bend = heading == null ? 0.0 : turned(_into(leg) - heading);
      final turn = heading == null
          ? Turn.start
          : bend.abs() < 0.5
              ? Turn.straight
              : bend.abs() > 2.7
                  ? Turn.around
                  : (bend > 0 ? Turn.right : Turn.left);
      final along = _length(leg) < 25 ? '' : _along(leg, {from, to});
      steps.add(WalkStep(turn, _length(leg).round(), leg, steps.isNotEmpty && steps.last.along == along ? '' : along));
      heading = _outOf(leg);
    }
  }
  return steps;
}

class Trail {
  Trail(this.points) {
    var sum = 0.0;
    _marks.add(0);
    for (var i = 1; i < points.length; i++) {
      sum += (points[i] - points[i - 1]).distance;
      _marks.add(sum);
    }
  }
  final List<Offset> points;
  final List<double> _marks = [];

  double get length => _marks.last;

  Offset at(double meters) {
    final d = meters.clamp(0.0, length);
    for (var i = 1; i < _marks.length; i++) {
      if (d > _marks[i]) continue;
      final size = _marks[i] - _marks[i - 1];
      return Offset.lerp(points[i - 1], points[i], size == 0 ? 0 : (d - _marks[i - 1]) / size)!;
    }
    return points.last;
  }

  double facing(double meters, double reach) => (at(meters + reach) - at(meters - reach * 0.4)).direction;
}
