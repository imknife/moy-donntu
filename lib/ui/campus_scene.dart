import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/campus_map.dart';
import '../domain/campus_plans.dart';
import 'theme.dart';

int _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!.toARGB32();

class SceneColors {
  SceneColors(Pal pal)
      : dark = pal.dark,
        roof = pal.dark ? const Color(0xFF323D4A) : const Color(0xFFF4F6F9),
        lit = pal.dark ? const Color(0xFF29323D) : const Color(0xFFD9E0E7),
        shade = pal.dark ? const Color(0xFF202831) : const Color(0xFFC3CCD6),
        campusRoof = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.34 : 0.2), pal.surface),
        campusLit = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.52 : 0.46), pal.surface),
        campusShade = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.4 : 0.64), pal.surface),
        onRoof = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.62 : 0.5), pal.surface),
        onLit = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.86 : 0.8), pal.surface),
        onShade = Color.alphaBlend(pal.link.withValues(alpha: pal.dark ? 0.68 : 0.96), pal.surface),
        plate = pal.dark ? Color.alphaBlend(pal.link.withValues(alpha: 0.14), pal.surface) : pal.surface,
        edge = pal.link,
        shadow = Colors.black.withValues(alpha: pal.dark ? 0.2 : 0.07);
  final bool dark;
  final Color roof, lit, shade, campusRoof, campusLit, campusShade, onRoof, onLit, onShade, plate, edge, shadow;
}

class SceneMesh {
  SceneMesh(this.view, this.colors, {required this.marked, this.cut, this.floor, this.pick}) {
    final order = [for (final b in campusBlocks) (view.flat(b.center).dy, b)]..sort((a, b) => a.$1.compareTo(b.$1));
    if (view.lift > 0.02) {
      final shadow = colors.shadow.toARGB32();
      for (final b in campusBlocks) {
        final tall = min(b.id != null && b.id == cut && floor != null ? floorBase(floor!) : b.height, 26.0);
        final shift = Offset(tall * 0.42, tall * 0.2);
        _face(b, 0, shadow, shift);
      }
      _shadows = _take();
    }
    for (final (_, b) in order) {
      b.id == null ? _plain(b) : (b.id == cut && floor != null ? _open(b, floor!) : _campus(b));
    }
    solids = _take();
  }

  final Projection view;
  final SceneColors colors;
  final Set<String> marked;
  final String? cut;
  final int? floor;
  final PlanRoom? pick;
  late final ui.Vertices solids;
  ui.Vertices? _shadows;

  final List<double> _at = [];
  final List<int> _tone = [];
  final List<int> _use = [];

  ui.Vertices? get shadows => _shadows;

  void dispose() {
    solids.dispose();
    _shadows?.dispose();
  }

  ui.Vertices _take() {
    final out = ui.Vertices.raw(VertexMode.triangles, Float32List.fromList(_at), colors: Int32List.fromList(_tone), indices: Uint16List.fromList(_use));
    _at.clear();
    _tone.clear();
    _use.clear();
    return out;
  }

  int _dot(Offset flat, int tone) => _put(flat.dx, flat.dy, tone);

  int _put(double x, double y, int tone) {
    _at
      ..add(x)
      ..add(y);
    _tone.add(tone);
    return _tone.length - 1;
  }

  void _quad(Offset a, Offset b, double low, double high, int top, int bottom) {
    _pane(view.flat(a), view.flat(b), low * view.lift, high * view.lift, top, bottom);
  }

  void _pane(Offset a, Offset b, double low, double high, int top, int bottom) {
    final i = _put(a.dx, a.dy - high, top);
    _put(b.dx, b.dy - high, top);
    _put(b.dx, b.dy - low, bottom);
    _put(a.dx, a.dy - low, bottom);
    _use
      ..add(i)
      ..add(i + 1)
      ..add(i + 2)
      ..add(i)
      ..add(i + 2)
      ..add(i + 3);
  }

  void _face(Block b, double z, int tone, [Offset shift = Offset.zero]) {
    final start = _tone.length;
    for (final p in b.ring) {
      _dot(view.flat(p + shift, z), tone);
    }
    for (final i in b.faces) {
      _use.add(start + i);
    }
  }

  void _rim(Block b, double z, double width, int tone) {
    final n = b.ring.length;
    for (var i = 0; i < n; i++) {
      final p = b.ring[i], q = b.ring[(i + 1) % n];
      final d = q - p;
      if (d.distance < 0.01) continue;
      final side = Offset(-d.dy, d.dx) / d.distance * width;
      final along = d / d.distance * width * 0.5;
      final k = _dot(view.flat(p - along, z), tone);
      _dot(view.flat(q + along, z), tone);
      _dot(view.flat(q + along + side, z), tone);
      _dot(view.flat(p - along + side, z), tone);
      _use.addAll([k, k + 1, k + 2, k, k + 2, k + 3]);
    }
  }

  List<(Offset, Offset, double)> _walls(Block b, {bool back = false}) {
    final out = <(Offset, Offset, double)>[];
    final n = b.ring.length;
    for (var i = 0; i < n; i++) {
      final p = b.ring[i], q = b.ring[(i + 1) % n];
      final d = view.flat(q) - view.flat(p);
      if (back ? d.dx <= 0 : d.dx >= 0) continue;
      final run = Offset(d.dx, d.dy / view.lean);
      out.add((p, q, (run.dy / run.distance + 1) / 2));
    }
    return out..sort((a, b) => (view.flat(a.$1).dy + view.flat(a.$2).dy).compareTo(view.flat(b.$1).dy + view.flat(b.$2).dy));
  }

  void _plain(Block b) {
    if (view.lift > 0.02) {
      for (final (p, q, t) in _walls(b)) {
        final tone = _mix(colors.lit, colors.shade, t);
        _quad(p, q, 0, b.height, tone, _mix(Color(tone), Colors.black, colors.dark ? 0.28 : 0.1));
      }
    }
    _face(b, b.height, (view.lift > 0.02 ? colors.roof : colors.lit).toARGB32());
  }

  void _storeys(Block b, double top, bool on) {
    for (final (p, q, t) in _walls(b)) {
      final tone = _mix(on ? colors.onLit : colors.campusLit, on ? colors.onShade : colors.campusShade, t);
      final glass = _mix(Color(tone), colors.dark ? const Color(0xFFFFE3A3) : Colors.white, colors.dark ? (on ? 0.62 : 0.34) : 0.6);
      _quad(p, q, 0, top, tone, _mix(Color(tone), Colors.black, colors.dark ? 0.34 : 0.16));
      final size = (q - p).distance;
      final count = size < 5 ? 0 : (size / 4.2).floor();
      final from = view.flat(p), step = (view.flat(q) - from) / max(1, count).toDouble();
      for (var i = 0; i < count; i++) {
        final a = from + step * (i + 0.24), c = from + step * (i + 0.76);
        for (var z = 0.0; z < top - 0.1; z += floorHeight) {
          _pane(a, c, (z + 1) * view.lift, (z + floorHeight - 0.75) * view.lift, glass, glass);
        }
      }
    }
  }

  void _campus(Block b) {
    final on = marked.contains(b.id);
    if (view.lift > 0.02) _storeys(b, b.height, on);
    _face(b, b.height, (on ? colors.onRoof : colors.campusRoof).toARGB32());
    _rim(b, b.height, on ? 1.3 : 0.9, _mix(on ? colors.onRoof : colors.campusRoof, colors.edge, on ? 1 : 0.7));
  }

  void _rooms(FloorPlan plan, double base) {
    const tall = 1.1;
    final raised = view.lift > 0.02;
    final quiet = Color.alphaBlend(colors.edge.withValues(alpha: colors.dark ? 0.3 : 0.16), colors.plate);
    final soft = Color.alphaBlend(colors.edge.withValues(alpha: colors.dark ? 0.16 : 0.07), colors.plate);
    final near = [...plan.rooms]..sort((a, b) => view.flat(a.area.center).dy.compareTo(view.flat(b.area.center).dy));
    for (final r in near) {
      if (r.kind == PlanKind.stairs) {
        _steps(r.area, base, quiet.toARGB32());
        continue;
      }
      final top = r == pick ? colors.edge : (r.kind == PlanKind.toilet ? soft : quiet);
      if (raised) {
        for (final (p, q, t) in _walls(r.block)) {
          final tone = _mix(Color.lerp(top, colors.edge, 0.28)!, Color.lerp(top, colors.edge, 0.5)!, t);
          _quad(p, q, base, base + tall, tone, tone);
        }
      }
      _face(r.block, base + (raised ? tall : 0), top.toARGB32());
    }
  }

  void _steps(Rect area, double z, int tone) {
    final tallWay = area.height > area.width;
    final size = tallWay ? area.height : area.width;
    final count = max(3, (size / 0.9).round());
    for (var i = 0; i < count; i++) {
      final a = size * (i + 0.15) / count, b = size * (i + 0.65) / count;
      final step = tallWay ? Rect.fromLTRB(area.left, area.top + a, area.right, area.top + b) : Rect.fromLTRB(area.left + a, area.top, area.left + b, area.bottom);
      final k = _dot(view.flat(step.topLeft, z), tone);
      _dot(view.flat(step.topRight, z), tone);
      _dot(view.flat(step.bottomRight, z), tone);
      _dot(view.flat(step.bottomLeft, z), tone);
      _use.addAll([k, k + 1, k + 2, k, k + 2, k + 3]);
    }
  }

  void _open(Block whole, int floor) {
    final base = floorBase(floor);
    const wall = 1.7;
    if (view.lift > 0.02 && base > 0) _storeys(whole, base, true);
    final plan = planOf(whole.id, floor);
    final b = plan?.outline ?? whole;
    if (plan != null) _face(whole, base, colors.campusRoof.toARGB32());
    _face(b, base, colors.plate.toARGB32());
    if (view.lift > 0.02) {
      for (final (p, q, t) in _walls(b, back: true)) {
        final tone = _mix(colors.onRoof, colors.onLit, t);
        _quad(p, q, base, base + wall, tone, tone);
      }
    }
    if (plan != null) _rooms(plan, base);
    if (view.lift > 0.02) {
      for (final (p, q, t) in _walls(b)) {
        final tone = _mix(colors.onLit, colors.onShade, t);
        _quad(p, q, base, base + wall, tone, tone);
      }
    }
    _rim(b, base + (view.lift > 0.02 ? wall : 0), 1.1, colors.edge.toARGB32());
  }
}
