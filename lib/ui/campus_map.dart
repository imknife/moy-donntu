import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../domain/campus_map.dart';
import '../domain/campus_map_data.dart';
import '../domain/campus_plans.dart';
import '../domain/campus_places.dart' show foodPlaces;
import '../domain/campus_walk.dart';
import 'campus_scene.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

const _minScale = 0.14;
const _maxScale = 9.0;

const double mapLean = 0.86;
const double mapTurn = -0.36;

class MapCamera extends ChangeNotifier {
  Offset center = mainCampus.center;
  double scale = 1;
  Size view = Size.zero;
  Projection look = Projection(0, 0);

  double get bearing => look.bearing;
  double get pitch => look.pitch;

  Offset toScreen(Offset world, [double z = 0]) => (look.flat(world, z) - look.flat(center)) * scale + view.center(Offset.zero);
  Offset toFlat(Offset screen) => (screen - view.center(Offset.zero)) / scale + look.flat(center);
  Offset toWorld(Offset screen, [double z = 0]) => look.world(toFlat(screen), z);

  void set(Offset nextCenter, double nextScale, {double? bearing, double? pitch}) {
    final s = nextScale.clamp(_minScale, _maxScale);
    final x = nextCenter.dx.clamp(-60.0, 520.0);
    final y = nextCenter.dy.clamp(-60.0, 2560.0);
    final turn = turned(bearing ?? look.bearing), lean = (pitch ?? look.pitch).clamp(0.0, 1.1);
    final same = turn == look.bearing && lean == look.pitch;
    if (s == scale && x == center.dx && y == center.dy && same) return;
    center = Offset(x, y);
    scale = s;
    if (!same) look = Projection(turn, lean);
    notifyListeners();
  }

  Offset centerFor(Offset world, Offset screen, double nextScale, Projection next) => next.world(next.flat(world) - (screen - view.center(Offset.zero)) / nextScale);

  void zoomAt(Offset screen, double nextScale, {double? bearing}) {
    final world = toWorld(screen);
    final s = nextScale.clamp(_minScale, _maxScale);
    set(centerFor(world, screen, s, bearing == null ? look : Projection(bearing, pitch)), s, bearing: bearing);
  }
}

class RoomPin {
  const RoomPin(this.room, this.at, {this.free = false, this.picked = false});
  final String room;
  final Offset at;
  final bool free;
  final bool picked;

  @override
  bool operator ==(Object other) => other is RoomPin && other.room == room && other.at == at && other.free == free && other.picked == picked;

  @override
  int get hashCode => Object.hash(room, at, free, picked);
}

class CampusMap extends StatefulWidget {
  const CampusMap({super.key, required this.camera, required this.onTap, this.onPlate, this.selected, this.from, this.to, this.route = RouteShape.none, this.leg, this.onTour, this.floor, this.pins = const [], this.padding = EdgeInsets.zero});
  final MapCamera camera;
  final void Function(String? building) onTap;
  final bool Function(Offset world, double reach)? onPlate;
  final int? floor;
  final List<RoomPin> pins;
  final String? selected;
  final String? from;
  final String? to;
  final RouteShape route;
  final List<Offset>? leg;
  final void Function(bool on)? onTour;
  final EdgeInsets padding;

  @override
  State<CampusMap> createState() => CampusMapState();
}

class CampusMapState extends State<CampusMap> with TickerProviderStateMixin {
  late final AnimationController _fly = AnimationController(vsync: this)..addListener(_step);
  late final AnimationController _glide = AnimationController.unbounded(vsync: this)..addListener(_slide);
  late final AnimationController _draw = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  Offset _fromCenter = Offset.zero, _toCenter = Offset.zero, _heading = Offset.zero, _start = Offset.zero;
  double _fromScale = 1, _toScale = 1, _pinch = 1;
  double _fromTurn = 0, _toTurn = 0, _fromLean = 0, _toLean = 0, _twist = 0;
  bool _twisting = false;
  Offset _focal = Offset.zero;
  Duration _lastTap = Duration.zero;
  Offset _lastSpot = Offset.zero;
  final Stopwatch _watch = Stopwatch()..start();
  late final AnimationController _walk = AnimationController(vsync: this)..addListener(_stride);
  late Trail _trail = Trail(widget.route.points);
  Duration _paced = Duration.zero;
  double _length = 0, _closeUp = 1;
  bool _placed = false;

  MapCamera get _camera => widget.camera;

  @override
  void didUpdateWidget(CampusMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved = !listEquals(oldWidget.route.points, widget.route.points);
    if (moved) {
      stopTour();
      _trail = Trail(widget.route.points);
    }
    if (oldWidget.from != widget.from || oldWidget.to != widget.to || moved) {
      if (!widget.route.isEmpty && context.motionEnabled) {
        _draw.forward(from: 0);
      } else {
        _draw.value = 1;
      }
      focus();
    } else if (!listEquals(oldWidget.leg, widget.leg)) {
      stopTour();
      widget.leg == null ? focus() : _fitPoints(widget.leg!, 22, true);
    } else if (widget.selected != null && (oldWidget.selected != widget.selected || (oldWidget.floor == null) != (widget.floor == null))) {
      focus();
    }
  }

  @override
  void dispose() {
    _fly.dispose();
    _glide.dispose();
    _draw.dispose();
    _walk.dispose();
    super.dispose();
  }

  void tour() {
    if (widget.route.isEmpty || !context.motionEnabled) return;
    _fly.stop();
    _glide.stop();
    _draw.value = 1;
    _length = _trail.length;
    _closeUp = _length < 700 ? 3.2 : 1.7;
    _paced = _watch.elapsed;
    widget.onTour?.call(true);
    _walk
      ..duration = Duration(milliseconds: (_length * 1000 / (_length < 700 ? 24 : 75)).clamp(5000, 32000).round())
      ..forward(from: 0).then((_) {
        if (!mounted) return;
        _walk.value = 0;
        widget.onTour?.call(false);
        _aim(mapTurn, mapLean, true);
      });
  }

  void endTour() {
    stopTour();
    _aim(mapTurn, mapLean, true);
  }

  void stopTour() {
    if (!_walk.isAnimating) return;
    _walk
      ..stop()
      ..value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTour?.call(false);
    });
  }

  void _stride() {
    if (!_walk.isAnimating) return;
    final now = _watch.elapsed;
    final k = 1 - exp(-(now - _paced).inMicroseconds / 1e6 * 3.2);
    _paced = now;
    final meters = _walk.value * _length;
    final bearing = _camera.bearing + turned(-pi / 2 - _trail.facing(meters, _length < 700 ? 16 : 45) - _camera.bearing) * k;
    final pitch = _camera.pitch + (mapLean - _camera.pitch) * k;
    final scale = _camera.scale * pow(_closeUp / _camera.scale, k);
    final middle = widget.padding.deflateRect(Offset.zero & _camera.view).center;
    final goal = _camera.centerFor(_trail.at(meters), middle, scale, Projection(bearing, pitch));
    _camera.set(Offset.lerp(_camera.center, goal, min(1, k * 2.4))!, scale, bearing: bearing, pitch: pitch);
  }

  String? get _cut => widget.floor == null ? null : widget.to ?? widget.selected;

  void focus({bool animate = true}) => _aim(_camera.bearing, _camera.pitch, animate);

  void lean() => _camera.pitch > 0.1 ? _turn(0, 0) : _turn(mapTurn, mapLean);

  void north() => _turn(0, _camera.pitch);

  void _turn(double bearing, double pitch) {
    final middle = widget.padding.deflateRect(Offset.zero & _camera.view).center;
    _moveTo(_camera.centerFor(_camera.toWorld(middle), middle, _camera.scale, Projection(bearing, pitch)), _camera.scale, true, bearing: bearing, pitch: pitch);
  }

  void _aim(double bearing, double pitch, bool animate, {bool slow = false}) {
    if (!widget.route.isEmpty) return _fitPoints([for (final id in [widget.from, widget.to]) ...?campusShapes[id], ...widget.route.points], 12, animate, bearing: bearing, pitch: pitch, slow: slow);
    final id = widget.selected ?? widget.to ?? widget.from;
    final shape = campusShapes[id];
    _fitPoints(shape ?? [for (final e in campusShapes.entries) if (e.key != '11') ...e.value], shape == null ? 10 : (widget.floor == null ? 46 : 14), animate, bearing: bearing, pitch: pitch, slow: slow);
  }

  void fit(Rect world, {bool animate = true}) => _fitPoints([world.topLeft, world.topRight, world.bottomLeft, world.bottomRight], 0, animate);

  void _fitPoints(List<Offset> points, double extra, bool animate, {double? bearing, double? pitch, bool slow = false}) {
    final room = widget.padding.deflateSize(_camera.view);
    if (room.width <= 0 || room.height <= 0) return;
    final look = Projection(bearing ?? _camera.bearing, pitch ?? _camera.pitch);
    final box = boundsOf([for (final p in points) look.flat(p)]).inflate(extra);
    final scale = min(room.width / box.width, room.height / box.height).clamp(_minScale, 4.5);
    final shift = Offset((widget.padding.right - widget.padding.left) / 2, (widget.padding.bottom - widget.padding.top) / 2);
    _moveTo(look.world(box.center + shift / scale), scale, animate, bearing: look.bearing, pitch: look.pitch, slow: slow);
  }

  void zoom(double factor) => _zoomTo(_camera.view.center(Offset.zero), factor);

  void _zoomTo(Offset screen, double factor) {
    final scale = (_camera.scale * factor).clamp(_minScale, _maxScale);
    _moveTo(_camera.centerFor(_camera.toWorld(screen), screen, scale, _camera.look), scale, true);
  }

  void _moveTo(Offset center, double scale, bool animate, {double? bearing, double? pitch, bool slow = false}) {
    stopTour();
    _glide.stop();
    _fly.stop();
    if (!animate || !context.motionEnabled) return _camera.set(center, scale, bearing: bearing, pitch: pitch);
    _fromCenter = _camera.center;
    _fromScale = _camera.scale;
    _fromTurn = _camera.bearing;
    _fromLean = _camera.pitch;
    _toCenter = center;
    _toScale = scale;
    _toTurn = _fromTurn + turned((bearing ?? _fromTurn) - _fromTurn);
    _toLean = pitch ?? _fromLean;
    _fly
      ..duration = Duration(milliseconds: slow ? 700 : 380)
      ..forward(from: 0);
  }

  void _step() {
    final t = Curves.easeInOutCubic.transform(_fly.value);
    final scale = _fromScale * pow(_toScale / _fromScale, t);
    final k = (_fromScale - _toScale).abs() < 1e-6 ? t : (1 / scale - 1 / _fromScale) / (1 / _toScale - 1 / _fromScale);
    _camera.set(Offset.lerp(_fromCenter, _toCenter, k)!, scale, bearing: _fromTurn + (_toTurn - _fromTurn) * t, pitch: _fromLean + (_toLean - _fromLean) * t);
  }

  void _slide() => _camera.set(_start - _camera.look.world(_heading * _glide.value / _camera.scale), _camera.scale);

  void _tap(Offset at) {
    final now = _watch.elapsed;
    final twice = now - _lastTap < const Duration(milliseconds: 280) && (at - _lastSpot).distance < 40;
    _lastTap = twice ? Duration.zero : now;
    _lastSpot = at;
    if (twice) return _zoomTo(at, 2);
    if (_cut != null && (widget.onPlate?.call(_camera.toWorld(at, floorBase(widget.floor!)), 24 / _camera.scale) ?? false)) return;
    widget.onTap(buildingUnder(_camera.toFlat(at), _camera.look, reach: 26 / _camera.scale));
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      if (_camera.view != size) {
        _camera.view = size;
        if (!_placed) {
          _placed = true;
          if (context.motionEnabled) {
            _aim(0, 0, false);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _aim(mapTurn, mapLean, true, slow: true);
            });
          } else {
            _aim(mapTurn, mapLean, false);
          }
        }
      }
      return Semantics(
        label: 'Карта корпусов',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(d.localPosition),
          onScaleStart: (d) {
            stopTour();
            _fly.stop();
            _glide.stop();
            _pinch = _camera.scale;
            _focal = d.localFocalPoint;
            _twist = _camera.bearing;
            _twisting = false;
          },
          onScaleUpdate: (d) {
            _camera.set(_camera.center - _camera.look.world((d.localFocalPoint - _focal) / _camera.scale), _camera.scale);
            _focal = d.localFocalPoint;
            if (d.pointerCount < 2) return;
            if (!_twisting && d.rotation.abs() > 0.16) {
              _twisting = true;
              _twist -= d.rotation;
            }
            _camera.zoomAt(d.localFocalPoint, _pinch * d.scale, bearing: _twisting ? _twist + d.rotation : null);
          },
          onScaleEnd: (d) {
            final v = d.velocity.pixelsPerSecond;
            if (v.distance < 120 || !context.motionEnabled) return;
            _heading = v / v.distance;
            _start = _camera.center;
            _glide.animateWith(FrictionSimulation(0.015, 0, min(v.distance, 4000)));
          },
          child: RepaintBoundary(child: CustomPaint(size: size, painter: _MapPainter(_camera, _draw, _walk, pal, widget.route, _trail, widget.leg, widget.selected, widget.from, widget.to, _cut, widget.floor, widget.pins))),
        ),
      );
    });
  }
}

class _Layers {
  _Layers(this.pal) {
    ui.Path shapes(String text, bool close) {
      final path = ui.Path();
      for (final line in text.split(';')) {
        path.addPolygon(decodeLine(line), close);
      }
      return path;
    }

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final dark = pal.dark;
    final ground = dark ? const Color(0xFF1B2129) : const Color(0xFFEDF0F3);
    land = ground;
    final road = dark ? const Color(0xFF333D49) : const Color(0xFFFFFFFF);
    final path = dark ? const Color(0xFF3D4956) : const Color(0xFFD3DAE1);
    canvas.drawPath(shapes(mapGreen, true), Paint()..color = dark ? const Color(0xFF1F2F2A) : const Color(0xFFD9EBD8));
    for (final (width, lines) in mapRoads) {
      canvas.drawPath(
        shapes(lines, false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width == 2 ? 1.6 : width.toDouble()
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = width == 2 ? path : road,
      );
    }
    picture = recorder.endRecording();
  }

  final Pal pal;
  late final ui.Picture picture;
  late final Color land;
  final Map<(String, double, Color, FontWeight), TextPainter> _texts = {};
  final Map<(String, double, Color), TextPainter> _signs = {};
  late final SceneColors _colors = SceneColors(pal);
  SceneMesh? _mesh;

  SceneMesh mesh(Projection look, Set<String> marked, String? cut, int? floor, PlanRoom? pick) {
    final old = _mesh;
    if (old != null && old.view.bearing == look.bearing && old.view.pitch == look.pitch && setEquals(old.marked, marked) && old.cut == cut && old.floor == floor && old.pick == pick) return old;
    final fresh = SceneMesh(look, _colors, marked: marked, cut: cut, floor: floor, pick: pick);
    old?.dispose();
    return _mesh = fresh;
  }

  void dispose() {
    picture.dispose();
    _mesh?.dispose();
  }

  TextPainter text(String value, double size, Color color, FontWeight weight) => _texts[(value, size, color, weight)] ??= (TextPainter(
        text: TextSpan(text: value, style: TextStyle(fontFamily: 'Onest', fontSize: size, height: 1.2, color: color, fontWeight: weight)),
        textDirection: TextDirection.ltr,
      )..layout());

  TextPainter sign(String name, double size, Color color) {
    final icon = iconRegistry[name]!;
    return _signs[(name, size, color)] ??= (TextPainter(
      text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, height: 1, color: color)),
      textDirection: TextDirection.ltr,
    )..layout());
  }

  static final List<_Layers> _kept = [];

  static _Layers of(Pal pal) {
    for (final l in _kept) {
      if (l.pal == pal) return l;
    }
    if (_kept.length > 1) _kept.removeAt(0).dispose();
    final fresh = _Layers(pal);
    _kept.add(fresh);
    return fresh;
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(this.camera, this.draw, this.walk, this.pal, this.route, this.trail, this.leg, this.selected, this.from, this.to, this.cut, this.floor, this.pins) : super(repaint: Listenable.merge([camera, draw, walk]));
  final MapCamera camera;
  final Animation<double> draw;
  final Animation<double> walk;
  final Pal pal;
  final RouteShape route;
  final Trail trail;
  final List<Offset>? leg;
  final String? selected;
  final String? from;
  final String? to;
  final String? cut;
  final int? floor;
  final List<RoomPin> pins;

  @override
  void paint(Canvas canvas, Size size) {
    final layers = _Layers.of(pal);
    final scale = camera.scale;
    final look = camera.look;
    final chosen = pins.where((p) => p.picked).firstOrNull;
    final plan = planOf(cut, floor);
    final mesh = layers.mesh(look, {?selected, ?from, ?to}, cut, floor, chosen == null ? null : plan?.roomAt(chosen.at));
    final middle = look.flat(camera.center);
    void place() {
      canvas.save();
      canvas.translate(size.width / 2, size.height / 2);
      canvas.scale(scale);
      canvas.translate(-middle.dx, -middle.dy);
    }

    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(layers.land, BlendMode.src);
    place();
    if (mesh.shadows case final shadows?) canvas.drawVertices(shadows, BlendMode.dst, Paint());
    canvas.transform(Float64List.fromList(look.matrix));
    canvas.drawPicture(layers.picture);
    canvas.restore();
    _streets(canvas, size, layers, scale);
    if (scale > 1.6) {
      for (final door in campusDoors) {
        final p = camera.toScreen(door);
        canvas.drawCircle(p, 4.5, Paint()..color = pal.surface);
        canvas.drawCircle(p, 3, Paint()..color = pal.link);
      }
    }
    if (scale > 2) _gates(canvas);
    final runs = _runs(size);
    _path(canvas, runs);
    place();
    canvas.drawVertices(mesh.solids, BlendMode.dst, Paint());
    canvas.restore();
    _ghost(canvas, runs);
    if (plan != null && scale > 3) {
      for (final r in plan.rooms) {
        if (r.kind == PlanKind.toilet) _badge(canvas, layers, camera.toScreen(r.area.center, floorBase(floor!)), 'toilet', 9);
      }
    }
    _pins(canvas, layers);
    final taken = <Offset>[];
    final marks = campusCenters.entries.toList()..sort((a, b) => (_on(b.key) ? 1 : 0) - (_on(a.key) ? 1 : 0));
    for (final e in marks) {
      if (e.key == cut && (pins.isNotEmpty || plan != null)) continue;
      final p = camera.toScreen(e.value, e.key == cut ? floorBase(floor!) : heightOf(e.key));
      if (p.dx < -30 || p.dy < -30 || p.dx > size.width + 30 || p.dy > size.height + 30) continue;
      final on = _on(e.key);
      final r = on ? 18.0 : 15.0;
      if (!on && taken.any((t) => (t - p).distance < 30)) continue;
      taken.add(p);
      canvas.drawCircle(p, r + 2, Paint()..color = on ? pal.surface : pal.link);
      canvas.drawCircle(p, r, Paint()..color = on ? pal.link : pal.surface);
      final text = layers.text(e.key, on ? 17 : 14, on ? pal.onLink : pal.link, FontWeight.w700);
      text.paint(canvas, p - text.size.center(Offset.zero));
      if (scale > 1.5 && route.isEmpty && cut == null && _canteens.contains(e.key)) _badge(canvas, layers, p + Offset(r + 9, r + 3), 'food', 10);
    }
    if (scale > 1) {
      for (final (i, (name, shape)) in extraShapes.indexed) {
        final p = camera.toScreen(boundsOf(shape).center, campusBlocks[campusBlocks.length - campusShapes.length - extraShapes.length + i].height);
        if (taken.any((t) => (t - p).distance < 34)) continue;
        _badge(canvas, layers, p, name.startsWith('Общежитие') ? 'bed' : 'sport', 12);
        if (scale < 2.4) continue;
        final text = layers.text(name, 11, pal.muted, FontWeight.w500);
        text.paint(canvas, p + Offset(-text.width / 2, 15));
      }
    }
  }

  void _pins(Canvas canvas, _Layers layers) {
    if (cut == null || floor == null) return;
    final base = floorBase(floor!);
    final taken = <Rect>[];
    for (final pin in [...pins]..sort((a, b) => (b.picked ? 1 : 0) - (a.picked ? 1 : 0))) {
      final p = camera.toScreen(pin.at, base);
      final fill = pin.picked ? pal.link : (pin.free ? pal.tint : pal.surface);
      final text = layers.text(pin.room.substring(pin.room.indexOf('.') + 1), 13, pin.picked ? pal.onLink : (pin.free ? pal.link : pal.text), FontWeight.w600);
      final box = Rect.fromCenter(center: p, width: text.width + 14, height: text.height + 8);
      if (taken.any(box.overlaps)) {
        canvas.drawCircle(p, 5, Paint()..color = pal.surface);
        canvas.drawCircle(p, 3.5, Paint()..color = pal.link);
        continue;
      }
      taken.add(box);
      final shape = RRect.fromRectAndRadius(box, const Radius.circular(8));
      canvas.drawRRect(shape, Paint()..color = fill);
      canvas.drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = pal.link,
      );
      text.paint(canvas, box.center - text.size.center(Offset.zero));
    }
  }

  static final Set<String> _canteens = {for (final f in foodPlaces) f.building};

  void _badge(Canvas canvas, _Layers layers, Offset at, String icon, double radius) {
    canvas.drawCircle(at, radius + 1.5, Paint()..color = pal.surface);
    canvas.drawCircle(at, radius, Paint()..color = pal.link);
    final sign = layers.sign(icon, radius * 1.25, pal.onLink);
    sign.paint(canvas, at - sign.size.center(Offset.zero));
  }

  bool _onWay(Offset at) {
    for (var i = 0; i + 1 < route.points.length; i++) {
      if (route.inside.contains(i)) continue;
      final a = route.points[i], d = route.points[i + 1] - a;
      if (d.distance < 40) continue;
      final t = (((at - a).dx * d.dx + (at - a).dy * d.dy) / d.distanceSquared).clamp(0.0, 1.0);
      if ((a + d * t - at).distance < 45) return true;
    }
    return false;
  }

  bool _on(String id) => id == selected || id == from || id == to;

  void _streets(Canvas canvas, Size size, _Layers layers, double scale) {
    if (scale < 1.5 && route.isEmpty) return;
    final color = pal.muted;
    final view = Offset.zero & size;
    final best = <String, (Offset, int, double)>{};
    for (final (name, x, y, angle) in mapStreets) {
      final at = Offset(x.toDouble(), y.toDouble());
      if (scale < 1.5 && !_onWay(at)) continue;
      final p = camera.toScreen(at);
      if (!view.contains(p)) continue;
      final far = (p - view.center).distance;
      if (best[name] case final old? when old.$3 <= far) continue;
      best[name] = (p, angle, far);
    }
    for (final MapEntry(key: name, value: (p, angle, _)) in best.entries) {
      canvas.save();
      canvas.translate(p.dx, p.dy);
      final way = camera.look.flat(Offset.fromDirection(angle * pi / 180)).direction;
      canvas.rotate(way.abs() > pi / 2 + 0.01 ? way + pi : way);
      final text = layers.text(name, 11, color, FontWeight.w500);
      text.paint(canvas, -text.size.center(Offset.zero));
      canvas.restore();
    }
  }

  void _gates(Canvas canvas) {
    for (final gate in campusGates) {
      final p = camera.toScreen(gate);
      canvas.drawCircle(p, 7, Paint()..color = pal.danger);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: p, width: 8, height: 2.6), const Radius.circular(1)), Paint()..color = pal.surface);
    }
  }

  List<(List<Offset>, bool)> _runs(Size size) {
    if (route.isEmpty) return const [];
    final seen = (Offset.zero & size).inflate(60);
    final out = <(List<Offset>, bool)>[];
    final end = draw.value < 1 ? trail.length * Motion.soft.transform(draw.value) : trail.length;
    var gone = 0.0;
    var open = false;
    for (var i = 0; i + 1 < route.points.length && gone < end; i++) {
      final a = route.points[i], b = route.points[i + 1];
      final span = (b - a).distance;
      final p = camera.toScreen(a), q = camera.toScreen(gone + span > end ? Offset.lerp(a, b, (end - gone) / span)! : b);
      gone += span;
      if (!seen.overlaps(Rect.fromPoints(p, q).inflate(1))) {
        open = false;
        continue;
      }
      final inner = route.inside.contains(i);
      if (!open || out.last.$2 != inner) out.add(([p], inner));
      out.last.$1.add(q);
      open = true;
    }
    return out;
  }

  void _path(Canvas canvas, List<(List<Offset>, bool)> runs) {
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (width, color) in [(11.0, pal.surface), (6.0, pal.link)]) {
      for (final (points, inner) in runs) {
        if (inner) continue;
        canvas.drawPath(
          ui.Path()..addPolygon(points, false),
          brush
            ..strokeWidth = width
            ..color = color,
        );
      }
    }
  }

  void _ghost(Canvas canvas, List<(List<Offset>, bool)> runs) {
    if (route.isEmpty) return;
    for (final (points, inner) in runs) {
      final dots = <Offset>[];
      for (final metric in (ui.Path()..addPolygon(points, false)).computeMetrics()) {
        for (var d = 0.0; d <= metric.length && dots.length < 400; d += 10) {
          dots.add(metric.getTangentForOffset(d)!.position);
        }
      }
      void spots(double width, Color color) => canvas.drawPoints(
            ui.PointMode.points,
            dots,
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = width
              ..color = color,
          );
      if (inner) spots(8, pal.surface);
      spots(inner ? 5 : 4, pal.link);
    }
    if (leg case final leg?) {
      final brush = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final path = ui.Path()..addPolygon([for (final p in leg) camera.toScreen(p)], false);
      canvas.drawPath(
        path,
        brush
          ..strokeWidth = 13
          ..color = pal.surface,
      );
      canvas.drawPath(
        path,
        brush
          ..strokeWidth = 8
          ..color = pal.link,
      );
    }
    for (final (p, on) in [(route.points.first, true), (route.points.last, draw.value == 1)]) {
      if (!on) continue;
      final at = camera.toScreen(p);
      canvas.drawCircle(at, 9, Paint()..color = pal.surface);
      canvas.drawCircle(at, 7, Paint()..color = pal.link);
      canvas.drawCircle(at, 3, Paint()..color = pal.surface);
    }
    if (walk.value > 0) {
      final at = camera.toScreen(trail.at(walk.value * trail.length));
      canvas.drawCircle(at, 22, Paint()..color = pal.link.withValues(alpha: 0.22));
      canvas.drawCircle(at, 12, Paint()..color = pal.surface);
      canvas.drawCircle(at, 9, Paint()..color = pal.link);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.pal != pal || !listEquals(old.route.points, route.points) || !listEquals(old.leg, leg) || old.selected != selected || old.from != from || old.to != to || old.cut != cut || old.floor != floor || !listEquals(old.pins, pins);
}
