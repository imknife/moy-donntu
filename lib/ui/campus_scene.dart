import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/campus_map.dart';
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
  SceneMesh(this.view, this.colors, {required this.marked, this.cut, this.floor}) {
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

  int _dot(Offset flat, int tone) {
    _at
      ..add(flat.dx)
      ..add(flat.dy);
    _tone.add(tone);
    return _tone.length - 1;
  }

  void _quad(Offset a, Offset b, double low, double high, int top, int bottom) {
    final i = _dot(view.flat(a, high), top);
    _dot(view.flat(b, high), top);
    _dot(view.flat(b, low), bottom);
    _dot(view.flat(a, low), bottom);
    _use.addAll([i, i + 1, i + 2, i, i + 2, i + 3]);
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
        _quad(p, q, 0, b.height, tone, tone);
      }
    }
    _face(b, b.height, (view.lift > 0.02 ? colors.roof : colors.lit).toARGB32());
  }

  void _storeys(Block b, double top, bool on) {
    for (final (p, q, t) in _walls(b)) {
      final tone = _mix(on ? colors.onLit : colors.campusLit, on ? colors.onShade : colors.campusShade, t);
      final line = _mix(Color(tone), colors.dark ? Colors.black : Colors.white, colors.dark ? 0.35 : 0.55);
      _quad(p, q, 0, top, tone, tone);
      for (var z = floorHeight; z < top - 0.1; z += floorHeight) {
        _quad(p, q, z - 0.28, z + 0.28, line, line);
      }
    }
  }

  void _campus(Block b) {
    final on = marked.contains(b.id);
    if (view.lift > 0.02) _storeys(b, b.height, on);
    _face(b, b.height, (on ? colors.onRoof : colors.campusRoof).toARGB32());
    _rim(b, b.height, on ? 1.3 : 0.9, _mix(on ? colors.onRoof : colors.campusRoof, colors.edge, on ? 1 : 0.7));
  }

  void _open(Block b, int floor) {
    final base = floorBase(floor);
    const wall = 1.7;
    if (view.lift > 0.02 && base > 0) _storeys(b, base, true);
    _face(b, base, colors.plate.toARGB32());
    if (view.lift > 0.02) {
      for (final (p, q, t) in _walls(b, back: true)) {
        final tone = _mix(colors.onRoof, colors.onLit, t);
        _quad(p, q, base, base + wall, tone, tone);
      }
      for (final (p, q, t) in _walls(b)) {
        final tone = _mix(colors.onLit, colors.onShade, t);
        _quad(p, q, base, base + wall, tone, tone);
      }
    }
    _rim(b, base + (view.lift > 0.02 ? wall : 0), 1.1, colors.edge.toARGB32());
  }
}
