import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../domain/campus_map.dart';
import '../domain/campus_map_data.dart';
import 'motion.dart';
import 'theme.dart';

const _minScale = 0.14;
const _maxScale = 9.0;

class MapCamera extends ChangeNotifier {
  Offset center = mainCampus.center;
  double scale = 1;
  Size view = Size.zero;

  Offset toScreen(Offset world) => (world - center) * scale + view.center(Offset.zero);
  Offset toWorld(Offset screen) => (screen - view.center(Offset.zero)) / scale + center;

  void set(Offset nextCenter, double nextScale) {
    final s = nextScale.clamp(_minScale, _maxScale);
    final x = nextCenter.dx.clamp(-60.0, 520.0);
    final y = nextCenter.dy.clamp(-60.0, 2560.0);
    if (s == scale && x == center.dx && y == center.dy) return;
    center = Offset(x, y);
    scale = s;
    notifyListeners();
  }

  void zoomAt(Offset screen, double nextScale) {
    final world = toWorld(screen);
    final s = nextScale.clamp(_minScale, _maxScale);
    set(world - (screen - view.center(Offset.zero)) / s, s);
  }
}

class CampusMap extends StatefulWidget {
  const CampusMap({super.key, required this.camera, required this.onTap, this.selected, this.from, this.to, this.padding = EdgeInsets.zero});
  final MapCamera camera;
  final void Function(String? building) onTap;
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
    } else if (oldWidget.selected != widget.selected && widget.selected != null) {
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

  void focus({bool animate = true}) {
    if (_route.isNotEmpty) return fit(boundsOf([..._route, campusCenters[widget.from]!, campusCenters[widget.to]!]).inflate(24), animate: animate);
    final id = widget.selected ?? widget.to ?? widget.from;
    final shape = campusShapes[id];
    fit(shape == null ? mainCampus.inflate(20) : boundsOf(shape).inflate(70), animate: animate);
  }

  void fit(Rect world, {bool animate = true}) {
    final room = widget.padding.deflateSize(_camera.view);
    if (room.width <= 0 || room.height <= 0) return;
    final scale = min(room.width / world.width, room.height / world.height).clamp(_minScale, 4.0);
    final shift = Offset((widget.padding.right - widget.padding.left) / 2, (widget.padding.bottom - widget.padding.top) / 2);
    _moveTo(world.center + shift / scale, scale, animate);
  }

  void zoom(double factor) => _zoomTo(_camera.view.center(Offset.zero), factor);

  void _zoomTo(Offset screen, double factor) {
    final scale = (_camera.scale * factor).clamp(_minScale, _maxScale);
    final world = _camera.toWorld(screen);
    _moveTo(world - (screen - _camera.view.center(Offset.zero)) / scale, scale, true);
  }

  void _moveTo(Offset center, double scale, bool animate) {
    _glide.stop();
    _fly.stop();
    if (!animate || !context.motionEnabled) return _camera.set(center, scale);
    _fromCenter = _camera.center;
    _fromScale = _camera.scale;
    _toCenter = center;
    _toScale = scale;
    _fly
      ..duration = const Duration(milliseconds: 380)
      ..forward(from: 0);
  }

  void _step() {
    final t = Curves.easeInOutCubic.transform(_fly.value);
    final scale = _fromScale * pow(_toScale / _fromScale, t);
    final k = (_fromScale - _toScale).abs() < 1e-6 ? t : (1 / scale - 1 / _fromScale) / (1 / _toScale - 1 / _fromScale);
    _camera.set(Offset.lerp(_fromCenter, _toCenter, k)!, scale);
  }

  void _slide() => _camera.set(_start - _heading * _glide.value / _camera.scale, _camera.scale);

  void _tap(Offset at) {
    final now = _watch.elapsed;
    final twice = now - _lastTap < const Duration(milliseconds: 280) && (at - _lastSpot).distance < 40;
    _lastTap = twice ? Duration.zero : now;
    _lastSpot = at;
    if (twice) return _zoomTo(at, 2);
    widget.onTap(buildingAt(_camera.toWorld(at), reach: 26 / _camera.scale));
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
          focus(animate: false);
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
          },
          onScaleUpdate: (d) {
            _camera.set(_camera.center - (d.localFocalPoint - _focal) / _camera.scale, _camera.scale);
            _focal = d.localFocalPoint;
            if (d.pointerCount > 1) _camera.zoomAt(d.localFocalPoint, _pinch * d.scale);
          },
          onScaleEnd: (d) {
            final v = d.velocity.pixelsPerSecond;
            if (v.distance < 120 || !context.motionEnabled) return;
            _heading = v / v.distance;
            _start = _camera.center;
            _glide.animateWith(FrictionSimulation(0.015, 0, min(v.distance, 4000)));
          },
          child: RepaintBoundary(child: CustomPaint(size: size, painter: _MapPainter(_camera, _draw, pal, _route, widget.selected, widget.from, widget.to))),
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
    canvas.drawPath(shapes(mapBlocks, true), Paint()..color = dark ? const Color(0xFF2A333E) : const Color(0xFFDCE1E7));
    for (final (_, shape) in extraShapes) {
      canvas.drawPath(ui.Path()..addPolygon(shape, true), Paint()..color = dark ? const Color(0xFF35424F) : const Color(0xFFC9D3DD));
    }
    picture = recorder.endRecording();
  }

  final Pal pal;
  late final ui.Picture picture;
  late final Color land;
  final Map<(String, double, Color, FontWeight), TextPainter> _texts = {};

  TextPainter text(String value, double size, Color color, FontWeight weight) => _texts[(value, size, color, weight)] ??= (TextPainter(
        text: TextSpan(text: value, style: TextStyle(fontFamily: 'Onest', fontSize: size, height: 1.2, color: color, fontWeight: weight)),
        textDirection: TextDirection.ltr,
      )..layout());

  static final List<_Layers> _kept = [];

  static _Layers of(Pal pal) {
    for (final l in _kept) {
      if (l.pal == pal) return l;
    }
    if (_kept.length > 1) _kept.removeAt(0).picture.dispose();
    final fresh = _Layers(pal);
    _kept.add(fresh);
    return fresh;
  }
}

final Map<String, ui.Path> _campusPaths = {for (final e in campusShapes.entries) e.key: ui.Path()..addPolygon(e.value, true)};

class _MapPainter extends CustomPainter {
  _MapPainter(this.camera, this.draw, this.pal, this.route, this.selected, this.from, this.to) : super(repaint: Listenable.merge([camera, draw]));
  final MapCamera camera;
  final Animation<double> draw;
  final Pal pal;
  final List<Offset> route;
  final String? selected;
  final String? from;
  final String? to;

  @override
  void paint(Canvas canvas, Size size) {
    final layers = _Layers.of(pal);
    final scale = camera.scale;
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(layers.land, BlendMode.src);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-camera.center.dx, -camera.center.dy);
    canvas.drawPicture(layers.picture);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    for (final e in _campusPaths.entries) {
      final on = _on(e.key);
      canvas.drawPath(e.value, Paint()..color = on ? Color.alphaBlend(pal.link.withValues(alpha: 0.38), pal.surface) : Color.alphaBlend(pal.link.withValues(alpha: 0.16), pal.surface));
      canvas.drawPath(
        e.value,
        edge
          ..strokeWidth = (on ? 2.4 : 1.4) / scale
          ..color = on ? pal.link : pal.link.withValues(alpha: 0.55),
      );
    }
    canvas.restore();
    if (scale > 0.75) _streets(canvas, size, layers);
    if (scale > 1.6) {
      for (final door in campusDoors) {
        final p = camera.toScreen(door);
        canvas.drawCircle(p, 4.5, Paint()..color = pal.surface);
        canvas.drawCircle(p, 3, Paint()..color = pal.link);
      }
    }
    _path(canvas);
    if (scale > 1.1) {
      for (final (name, shape) in extraShapes) {
        _label(canvas, layers.text(name, 11, pal.muted, FontWeight.w500), camera.toScreen(boundsOf(shape).center));
      }
    }
    final taken = <Offset>[];
    final marks = campusCenters.entries.toList()..sort((a, b) => (_on(b.key) ? 1 : 0) - (_on(a.key) ? 1 : 0));
    for (final e in marks) {
      final p = camera.toScreen(e.value);
      if (p.dx < -30 || p.dy < -30 || p.dx > size.width + 30 || p.dy > size.height + 30) continue;
      final on = _on(e.key);
      final r = on ? 17.0 : 14.0;
      if (!on && taken.any((t) => (t - p).distance < 30)) continue;
      taken.add(p);
      canvas.drawCircle(p, r + 2, Paint()..color = pal.surface);
      canvas.drawCircle(p, r, Paint()..color = on ? pal.link : pal.surface);
      if (!on) {
        canvas.drawCircle(
          p,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = pal.link,
        );
      }
      final text = layers.text(e.key, on ? 16 : 14, on ? pal.onLink : pal.link, FontWeight.w700);
      text.paint(canvas, p - text.size.center(Offset.zero));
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
      canvas.rotate(angle * pi / 180);
      final text = layers.text(name, 11, color, FontWeight.w500);
      text.paint(canvas, -text.size.center(Offset.zero));
      canvas.restore();
    }
  }

  void _label(Canvas canvas, TextPainter text, Offset at) => text.paint(canvas, at - text.size.center(Offset.zero));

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
  bool shouldRepaint(_MapPainter old) => old.pal != pal || old.route != route || old.selected != selected || old.from != from || old.to != to;
}
