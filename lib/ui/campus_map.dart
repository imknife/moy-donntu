import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../domain/campus_map.dart';
import '../domain/campus_map_data.dart';
import 'campus_scene.dart';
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
  const CampusMap({super.key, required this.camera, required this.onTap, this.onPlate, this.selected, this.from, this.to, this.floor, this.pins = const [], this.padding = EdgeInsets.zero});
  final MapCamera camera;
  final void Function(String? building) onTap;
  final bool Function(Offset world, double reach)? onPlate;
  final int? floor;
  final List<RoomPin> pins;
  final String? selected;
  final String? from;
  final String? to;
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
  List<Offset> _route = const [];
  bool _placed = false;

  MapCamera get _camera => widget.camera;

  @override
  void initState() {
    super.initState();
    _route = _line();
  }

  @override
  void didUpdateWidget(CampusMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.from != widget.from || oldWidget.to != widget.to) {
      _route = _line();
      if (_route.isNotEmpty && context.motionEnabled) {
        _draw.forward(from: 0);
      } else {
        _draw.value = 1;
      }
      focus();
    } else if (widget.selected != null && (oldWidget.selected != widget.selected || (oldWidget.floor == null) != (widget.floor == null))) {
      focus();
    }
  }

  @override
  void dispose() {
    _fly.dispose();
    _glide.dispose();
    _draw.dispose();
    super.dispose();
  }

  List<Offset> _line() => widget.from == null || widget.to == null ? const [] : routeLine(widget.from!, widget.to!);

  String? get _cut => widget.floor == null ? null : widget.to ?? widget.selected;

  void focus({bool animate = true}) => _aim(_camera.bearing, _camera.pitch, animate);

  void lean() => _camera.pitch > 0.1 ? _turn(0, 0) : _turn(mapTurn, mapLean);

  void north() => _turn(0, _camera.pitch);

  void _turn(double bearing, double pitch) {
    final middle = widget.padding.deflateRect(Offset.zero & _camera.view).center;
    _moveTo(_camera.centerFor(_camera.toWorld(middle), middle, _camera.scale, Projection(bearing, pitch)), _camera.scale, true, bearing: bearing, pitch: pitch);
  }

  void _aim(double bearing, double pitch, bool animate, {bool slow = false}) {
    if (_route.isNotEmpty) return _fitPoints([for (final id in [widget.from, widget.to]) ...?campusShapes[id], ..._route], 12, animate, bearing: bearing, pitch: pitch, slow: slow);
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
          child: RepaintBoundary(child: CustomPaint(size: size, painter: _MapPainter(_camera, _draw, pal, _route, widget.selected, widget.from, widget.to, _cut, widget.floor, widget.pins))),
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
  late final SceneColors _colors = SceneColors(pal);
  SceneMesh? _mesh;

  SceneMesh mesh(Projection look, Set<String> marked, String? cut, int? floor) {
    final old = _mesh;
    if (old != null && old.view.bearing == look.bearing && old.view.pitch == look.pitch && setEquals(old.marked, marked) && old.cut == cut && old.floor == floor) return old;
    final fresh = SceneMesh(look, _colors, marked: marked, cut: cut, floor: floor);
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
  _MapPainter(this.camera, this.draw, this.pal, this.route, this.selected, this.from, this.to, this.cut, this.floor, this.pins) : super(repaint: Listenable.merge([camera, draw]));
  final MapCamera camera;
  final Animation<double> draw;
  final Pal pal;
  final List<Offset> route;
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
    final mesh = layers.mesh(look, {?selected, ?from, ?to}, cut, floor);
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
    if (scale > 0.75) _streets(canvas, size, layers);
    if (scale > 1.6) {
      for (final door in campusDoors) {
        final p = camera.toScreen(door);
        canvas.drawCircle(p, 4.5, Paint()..color = pal.surface);
        canvas.drawCircle(p, 3, Paint()..color = pal.link);
      }
    }
    place();
    canvas.drawVertices(mesh.solids, BlendMode.dst, Paint());
    canvas.restore();
    _path(canvas);
    _pins(canvas, layers);
    final taken = <Offset>[];
    final marks = campusCenters.entries.toList()..sort((a, b) => (_on(b.key) ? 1 : 0) - (_on(a.key) ? 1 : 0));
    for (final e in marks) {
      if (e.key == cut && pins.isNotEmpty) continue;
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
    }
    if (scale > 1.1) {
      for (final (i, (name, shape)) in extraShapes.indexed) {
        final p = camera.toScreen(boundsOf(shape).center, campusBlocks[campusBlocks.length - campusShapes.length - extraShapes.length + i].height);
        final text = layers.text(name, 11, pal.muted, FontWeight.w500);
        if (!taken.any(Rect.fromCenter(center: p, width: text.width, height: text.height).inflate(20).contains)) text.paint(canvas, p - text.size.center(Offset.zero));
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

  bool _on(String id) => id == selected || id == from || id == to;

  void _streets(Canvas canvas, Size size, _Layers layers) {
    final color = pal.muted;
    for (final (name, x, y, angle) in mapStreets) {
      final p = camera.toScreen(Offset(x.toDouble(), y.toDouble()));
      if (p.dx < -60 || p.dy < -60 || p.dx > size.width + 60 || p.dy > size.height + 60) continue;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      final way = camera.look.flat(Offset.fromDirection(angle * pi / 180)).direction;
      canvas.rotate(way.abs() > pi / 2 + 0.01 ? way + pi : way);
      final text = layers.text(name, 11, color, FontWeight.w500);
      text.paint(canvas, -text.size.center(Offset.zero));
      canvas.restore();
    }
  }

  void _path(Canvas canvas) {
    if (route.length < 2) return;
    final path = ui.Path()..addPolygon([for (final p in route) camera.toScreen(p)], false);
    var shown = path;
    if (draw.value < 1) {
      final metric = path.computeMetrics().first;
      shown = metric.extractPath(0, metric.length * Motion.soft.transform(draw.value));
    }
    final brush = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      shown,
      brush
        ..strokeWidth = 9
        ..color = pal.surface,
    );
    canvas.drawPath(
      shown,
      brush
        ..strokeWidth = 5
        ..color = pal.link,
    );
    for (final (p, on) in [(route.first, true), (route.last, draw.value == 1)]) {
      if (!on) continue;
      final at = camera.toScreen(p);
      canvas.drawCircle(at, 7, Paint()..color = pal.link);
      canvas.drawCircle(at, 3.5, Paint()..color = pal.surface);
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.pal != pal || old.route != route || old.selected != selected || old.from != from || old.to != to || old.cut != cut || old.floor != floor || !listEquals(old.pins, pins);
}
