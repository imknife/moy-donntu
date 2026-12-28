import 'dart:math';

import 'package:flutter/material.dart';

import 'fox.dart';

final _paths = <String, Path>{};
final _token = RegExp(r'[MLCQZ]|-?\d*\.?\d+');

Path shape(String d) => _paths[d] ??= _parse(d);

Path _parse(String d) {
  final path = Path();
  final tokens = [for (final m in _token.allMatches(d)) m[0]!];
  var i = 0;
  var op = 'M';
  double n() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if ('MLCQZ'.contains(tokens[i])) {
      op = tokens[i++];
      if (op == 'Z') {
        path.close();
        continue;
      }
    }
    switch (op) {
      case 'M':
        path.moveTo(n(), n());
        op = 'L';
      case 'L':
        path.lineTo(n(), n());
      case 'C':
        path.cubicTo(n(), n(), n(), n(), n(), n());
      case 'Q':
        path.quadraticBezierTo(n(), n(), n(), n());
    }
  }
  return path;
}

class Pen {
  Pen(this.canvas);
  final Canvas canvas;
  final Paint _fill = Paint()..isAntiAlias = true;
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void fill(String d, int color) => canvas.drawPath(shape(d), _fill..color = Color(color));

  void line(String d, int color, double width) => canvas.drawPath(
      shape(d),
      _line
        ..color = Color(color)
        ..strokeWidth = width);

  void dot(double x, double y, double r, int color) => canvas.drawCircle(Offset(x, y), r, _fill..color = Color(color));

  void oval(double x, double y, double rx, double ry, int color, [double turn = 0]) {
    canvas.save();
    canvas.translate(x, y);
    if (turn != 0) canvas.rotate(turn);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2), _fill..color = Color(color));
    canvas.restore();
  }

  void box(double l, double t, double w, double h, double r, int color) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)), _fill..color = Color(color));

  void ring(double x, double y, double r, int color, double width) => canvas.drawCircle(
      Offset(x, y),
      r,
      _line
        ..color = Color(color)
        ..strokeWidth = width);

  void clipped(String d, void Function() body) {
    canvas.save();
    canvas.clipPath(shape(d));
    body();
    canvas.restore();
  }

  void at(double x, double y, void Function() body, {double scale = 1, double turn = 0}) {
    canvas.save();
    canvas.translate(x, y);
    if (turn != 0) canvas.rotate(turn);
    if (scale != 1) canvas.scale(scale);
    body();
    canvas.restore();
  }
}

const _red = 0xFFD23B45;
const _redDeep = 0xFFA82833;
const _gold = 0xFFF2B33D;
const _goldDeep = 0xFFC98518;
const _green = 0xFF3E9B63;
const _greenDeep = 0xFF23704A;
const _wood = 0xFFB4743E;
const _woodDeep = 0xFF7E4B24;
const _cream = 0xFFFFF4E2;
const _white = 0xFFFFFFFF;
const _shade = 0xFFC9DCEB;
const _sky = 0xFF5BA6E0;
const _skyDeep = 0xFF2F75B5;
const _ink = 0xFF474259;
const _violet = 0xFF8E74D8;
const _violetDeep = 0xFF6247B4;
const _pink = 0xFFEE7FA8;
const _pinkDeep = 0xFFCB4C7E;

void _petals(Pen k, double x, double y, double r, int petal, int core, {int count = 5}) {
  for (var i = 0; i < count; i++) {
    final a = -pi / 2 + i * 2 * pi / count;
    k.dot(x + cos(a) * r, y + sin(a) * r, r * 0.78, petal);
  }
  k.dot(x, y, r * 0.62, core);
}

void paintBlossom(Pen k, double x, double y, double r, int petal, int core) => _petals(k, x, y, r, petal, core);

void paintCrystal(Pen k, double x, double y, double r, int color, double width) {
  for (var i = 0; i < 6; i++) {
    k.at(x, y, () => k.line('M0 0 L0 -10 M-3 -8.4 L0 -5.6 L3 -8.4', color, width * 10 / r), scale: r / 10, turn: i * pi / 3);
  }
}

void _outfit(Pen k, String id) => k.at(24, 31, () => paintFoxHead(k, outfit: id), scale: 1.25);

final Map<String, void Function(Pen k)> _art = {
  'santa': (k) => _outfit(k, 'santa'),
  'antlers': (k) => k.at(0, 3, () => _outfit(k, 'antlers')),
  'bow': (k) => k.at(0, -5, () => _outfit(k, 'bow')),
  'beanie': (k) => _outfit(k, 'beanie'),
  'muffs': (k) => k.at(0, -3, () => _outfit(k, 'muffs')),
  'bandana': (k) => k.at(0, -6, () => _outfit(k, 'bandana')),
  'wreath': (k) => k.at(0, -2, () => _outfit(k, 'wreath')),
  'fox': (k) => k.at(0, -3, () => _outfit(k, '')),
  'tangerine': (k) {
    k.oval(24, 28, 17, 15, 0xFFF28A22);
    k.clipped('M7 28 C7 19 15 13 24 13 C33 13 41 19 41 28 C41 37 33 43 24 43 C15 43 7 37 7 28 Z', () => k.oval(30, 36, 18, 12, 0xFFD96F10));
    k.clipped('M7 28 C7 19 15 13 24 13 C33 13 41 19 41 28 C41 37 33 43 24 43 C15 43 7 37 7 28 Z', () => k.oval(21, 25, 17, 14, 0xFFF79A35));
    k.oval(16, 21, 4.5, 2.6, 0xFFFFC98A, -0.6);
    for (final (x, y) in const [(26.0, 33.0), (32.0, 27.0), (20.0, 35.0), (33.0, 34.0), (14.0, 30.0)]) {
      k.dot(x, y, 0.8, 0xFFD96F10);
    }
    k.fill('M24 14 C26 6 35 3 41 6 C39 13 32 17 24 14 Z', _green);
    k.line('M25 13.5 C29 11 34 8 38 7.5', _greenDeep, 1.4);
    k.line('M24 15 L23 11', _woodDeep, 2.6);
  },
  'ball': (k) {
    const round = 'M24 13 C33 13 40 20 40 28.5 C40 37 33 44 24 44 C15 44 8 37 8 28.5 C8 20 15 13 24 13 Z';
    k.line('M24 9 C24 5 29 5 28 8.5', _goldDeep, 1.8);
    k.box(19.5, 8.5, 9, 6.5, 2, _gold);
    k.fill(round, _red);
    k.clipped(round, () {
      k.oval(32, 38, 18, 15, _redDeep);
      k.oval(21, 25, 18, 16, _red);
      k.fill('M6 25 C16 30 32 30 42 25 L42 34 C32 39 16 39 6 34 Z', _cream);
      k.line('M8 29.5 L12 33.5 L16 30.5 L20 35 L24 31.5 L28 35 L32 30.5 L36 33.5 L40 29.5', _gold, 1.9);
    });
    k.oval(16, 20.5, 4, 2.3, 0xFFF29AA0, -0.7);
  },
  'gingerbread': (k) {
    const man = 'M24 4 C30 4 33 8 33 13 C33 16 31.6 18 30 19.4 L39 19 C44 19 44 27 39 27 L31.5 27 L37 38 C39 43 32 46 29.4 42 L24 34 L18.6 42 C16 46 9 43 11 38 L16.5 27 L9 27 C4 27 4 19 9 19 L18 19.4 C16.4 18 15 16 15 13 C15 8 18 4 24 4 Z';
    k.line(man, 0xFF8C5427, 2);
    k.fill(man, 0xFFC27C41);
    k.line('M7.5 21 L8.6 25 M40.5 21 L39.4 25 M14 38.6 L17.6 41 M34 38.6 L30.4 41', _cream, 1.7);
    k.dot(20.4, 11.6, 1.5, _ink);
    k.dot(27.6, 11.6, 1.5, _ink);
    k.line('M20.4 15 C22 17 26 17 27.6 15', _cream, 1.6);
    k.dot(24, 22.4, 1.8, _red);
    k.dot(24, 28.4, 1.8, _green);
  },
  'fir': (k) {
    k.line('M8 40 C18 34 30 24 40 9', _woodDeep, 2.4);
    for (var i = 0; i < 9; i++) {
      final t = i / 8;
      final x = 10 + 28 * t, y = 38.6 - 27 * t - 4 * sin(t * pi) * -0.6;
      final len = 14 - 7 * t;
      k.at(x, y, () {
        k.line('M0 0 L-3 -10', i.isEven ? _green : _greenDeep, 2.6);
        k.line('M0 0 L10 3', i.isEven ? _greenDeep : _green, 2.6);
      }, scale: len / 10, turn: -0.15);
    }
    k.line('M40 9 L42 5', _green, 2.6);
    k.dot(15, 38, 4.4, _red);
    k.dot(22.4, 39.6, 4, _redDeep);
    k.dot(18.4, 31.8, 3.6, _red);
    k.dot(13.8, 36.6, 1.2, 0xFFF7B3B7);
    k.dot(17.4, 30.8, 1, 0xFFF7B3B7);
  },
  'bell': (k) {
    k.dot(24, 39, 4.6, _goldDeep);
    k.fill('M24 10 C14 10 13 19 12.6 26 C12.3 31 9.6 33 8 37.6 L40 37.6 C38.4 33 35.7 31 35.4 26 C35 19 34 10 24 10 Z', _gold);
    k.fill('M27 10.4 C33.6 12 35 19 35.4 26 C35.7 31 38.4 33 40 37.6 L31 37.6 C33 30 32 17 27 10.4 Z', _goldDeep);
    k.box(6.6, 34.8, 34.8, 4.4, 2.2, 0xFFFFCB66);
    k.line('M17.4 18 C16.6 21 16.6 23 16.4 26', 0xFFFFE3A3, 2.2);
    k.fill('M24 10 C18 3 11 4 12 9 C12.6 13 19 13 24 10 Z', _red);
    k.fill('M24 10 C30 3 37 4 36 9 C35.4 13 29 13 24 10 Z', _redDeep);
    k.dot(24, 9.6, 3, _red);
  },
  'candy': (k) {
    const cane = 'M31 42 L31 18 C31 7 15 7 15 18 L15 21';
    k.line(cane, 0xFFDDA6AB, 10);
    k.line(cane, _white, 8.4);
    for (final m in shape(cane).computeMetrics()) {
      for (var d = 1.0; d < m.length; d += 9) {
        k.canvas.drawPath(
            m.extractPath(d, d + 4.2),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 8.4
              ..color = const Color(_red));
      }
    }
    k.fill('M31 31 C24 25 17 28 19 32 C20 36 27 35 31 31 Z', _green);
    k.fill('M31 31 C38 25 45 28 43 32 C42 36 35 35 31 31 Z', _greenDeep);
    k.dot(31, 31, 2.8, _green);
  },
  'snowman': (k) {
    k.line('M12 27 L4 20 M6 22 L4 25 M36 27 L44 20 M42 22 L44 25', _woodDeep, 1.8);
    k.dot(24, 34, 12.4, _shade);
    k.dot(23.4, 33.2, 11.4, _white);
    k.dot(24, 18, 9, _shade);
    k.dot(23.5, 17.5, 8.1, _white);
    k.fill('M17 24 C21 27.4 27 27.4 31 24 L32 27.4 C27 31 21 31 16 27.4 Z', _red);
    k.fill('M28 27.6 L32 26 L34.4 35 L30 36 Z', _redDeep);
    k.dot(20.6, 16.6, 1.3, _ink);
    k.dot(26.8, 16.6, 1.3, _ink);
    k.fill('M23.4 18.4 L32 20.4 L23.4 21.6 Z', 0xFFF08A24);
    k.box(15, 8.6, 18, 3, 1.5, _ink);
    k.box(18, 0.8, 12, 9, 1.6, _ink);
    k.box(18, 6, 12, 2.4, 0, _red);
    k.dot(23, 33.4, 1.3, _ink);
    k.dot(23, 38.6, 1.3, _ink);
  },
  'mitten': (k) {
    const hand = 'M12 32 L11 17 C11 5 29 4 30 16 L30.4 22 C32 18 37 15.6 40 18.6 C43 22 38 27 34 30 L33 33 Z';
    k.fill(hand, _red);
    k.clipped(hand, () {
      k.fill('M27 4 C30 12 29 24 30 34 L44 34 L44 4 Z', _redDeep);
      k.line('M10 27 L14 23 L18 27 L22 23 L26 27 L30 23 L34 27', _cream, 2);
    });
    paintCrystal(k, 20, 15, 5, _cream, 1.4);
    k.box(9.4, 31, 25.4, 11, 4.4, _shade);
    k.box(9.4, 31, 24.4, 9.8, 4.4, _white);
    k.line('M14.6 33.6 L14.6 37.8 M19.4 33.6 L19.4 37.8 M24.2 33.6 L24.2 37.8 M29 33.6 L29 37.8', _shade, 1.6);
  },
  'ice': (k) {
    k.fill('M20 5 L30 11 L29 40 L18 43 L12 34 L13 13 Z', 0xFF8CC7EE);
    k.fill('M20 5 L21 19 L18 43 L12 34 L13 13 Z', 0xFFBFE3F8);
    k.fill('M20 5 L30 11 L21 19 Z', 0xFFE2F4FD);
    k.fill('M33 20 L39 25 L38 41 L31 43 L28 36 L29 25 Z', _sky);
    k.fill('M33 20 L33 29 L31 43 L28 36 L29 25 Z', 0xFF9BD0F2);
    k.fill('M10 29 L14 33 L14 42 L9 43 L6 38 L7 32 Z', _sky);
    k.line('M16.4 17 L16 28', _white, 1.8);
  },
  'cocoa': (k) {
    k.line('M18 9 C15.6 6.6 20 5 18 2 M25 9 C22.6 6.6 27 5 25 2', 0xFFB9C6D2, 2);
    k.ring(35, 26, 6, _redDeep, 4);
    k.fill('M8 15 L35 15 L33.4 36 C33 41 29.6 43 26 43 L17 43 C13.4 43 10 41 9.6 36 Z', _red);
    k.fill('M28 15 L35 15 L33.4 36 C33 41 29.6 43 26 43 L22 43 C27.6 39 28.4 28 28 15 Z', _redDeep);
    k.oval(21.5, 15, 13.5, 3.6, 0xFF6B3E26);
    k.box(12.6, 10.4, 8, 6, 2, _shade);
    k.box(12.6, 10, 7.6, 5.4, 2, _white);
    k.box(21.6, 11.6, 8, 5.6, 2, _shade);
    k.box(21.6, 11.2, 7.6, 5, 2, _cream);
    paintCrystal(k, 18.6, 29.4, 6.6, _cream, 1.7);
  },
  'snowflake': (k) {
    paintCrystal(k, 24, 24, 20, _skyDeep, 3.4);
    for (var i = 0; i < 6; i++) {
      k.at(24, 24, () => k.dot(0, -20.4, 1.9, _sky), turn: i * pi / 3);
    }
    k.dot(24, 24, 3.6, _sky);
  },
  'snowdrop': (k) {
    k.line('M17 45 C17 30 18 16 27 9 C31 6 34 9 33 14', _greenDeep, 2.4);
    k.fill('M16 45 C9 38 7 28 9 19 C15 26 18 35 18 45 Z', _green);
    k.fill('M19 45 C22 39 28 34 35 33 C32 40 26 44 19 45 Z', _green);
    k.oval(33, 14.4, 3.4, 2.8, _greenDeep);
    k.fill('M31 15 C24 19 23 27 27 31 C31 28 33 21 33 15 Z', _shade);
    k.fill('M35 15 C42 19 43 27 39 31 C35 28 33 21 33 15 Z', _shade);
    k.fill('M33 15 C28 20 28.6 29 33 33.4 C37.4 29 38 20 33 15 Z', _white);
    k.line('M31.4 29.6 L33 31.4 L34.6 29.6', _green, 1.5);
  },
  'tulip': (k) {
    k.line('M24 46 L24 24', _greenDeep, 2.8);
    k.fill('M23.6 46 C13 43 9 34 9 25 C17 28 23 35 23.6 46 Z', _green);
    k.fill('M24.4 46 C34 44 39 36 40 28 C31 30 25 37 24.4 46 Z', _greenDeep);
    k.fill('M13 8 C16 9 18.6 11 20 13 L24 4 L28 13 C29.4 11 32 9 35 8 C37 19 34 28 24 28 C14 28 11 19 13 8 Z', _pinkDeep);
    k.fill('M24 4 C31 11 32 21 24 28 C16 21 17 11 24 4 Z', _pink);
    k.line('M21.4 14 C20.8 17 21 19.6 22 22', 0xFFFBC4D7, 1.8);
  },
  'butterfly': (k) {
    k.fill('M24 22 C18 8 4 6 4 15 C4 24 14 27 24 25 Z', 0xFFF29A3A);
    k.fill('M24 22 C30 8 44 6 44 15 C44 24 34 27 24 25 Z', 0xFFE07F1D);
    k.fill('M24 25 C14 25 8 31 11 37 C15 44 23 36 24 27 Z', _violet);
    k.fill('M24 25 C34 25 40 31 37 37 C33 44 25 36 24 27 Z', _violetDeep);
    k.dot(11.4, 15.4, 3, _cream);
    k.dot(36.6, 15.4, 3, _cream);
    k.dot(16.6, 33.6, 2, _cream);
    k.dot(31.4, 33.6, 2, _cream);
    k.line('M24 17 L24 35', _ink, 3.2);
    k.line('M24 17 C23 12 21 10 18.6 9 M24 17 C25 12 27 10 29.4 9', _ink, 1.5);
  },
  'birdhouse': (k) {
    k.box(22, 36, 4, 11, 1, _woodDeep);
    k.box(12, 16, 24, 22, 2, _wood);
    k.box(27, 16, 9, 22, 2, 0xFF9B6031);
    k.fill('M24 3 L42 17 L38.6 20.6 L24 9.6 L9.4 20.6 L6 17 Z', _red);
    k.dot(24, 24, 5.6, _woodDeep);
    k.dot(24.6, 25, 4, _sky);
    k.dot(25.8, 23.8, 0.9, _ink);
    k.fill('M27.8 24.6 L32 26 L27.6 27 Z', _gold);
    k.line('M20 33.4 L28 33.4', _woodDeep, 2.2);
  },
  'lilac': (k) {
    k.line('M22 46 C23 40 24 34 24 26', _greenDeep, 2.4);
    k.fill('M23 42 C12 42 7 35 6 28 C15 28 22 33 23 42 Z', _green);
    k.fill('M24 41 C35 41 41 35 42 28 C33 28 25 33 24 41 Z', _greenDeep);
    for (final (x, y, c) in const [
      (17.0, 30.0, _violetDeep), (31.0, 30.0, _violetDeep), (24.0, 31.0, _violet), (14.6, 23.0, _violet), (33.4, 23.0, _violet),
      (20.0, 23.6, _violetDeep), (28.0, 23.6, _violetDeep), (17.4, 16.0, _violet), (30.6, 16.0, _violet), (24.0, 16.6, _violetDeep), (20.6, 9.4, _violet), (27.4, 9.4, _violetDeep), (24.0, 4.6, _violet),
    ]) {
      _petals(k, x, y, 2.9, c, 0xFFF3E6B0, count: 4);
    }
  },
  'boat': (k) {
    k.fill('M24 5 L24 29 L10 29 Z', _white);
    k.fill('M24 5 L38 29 L24 29 Z', _shade);
    k.fill('M4 25 L15 29 L33 29 L44 25 L36 39 L12 39 Z', 0xFFE8F1F8);
    k.fill('M24 29 L33 29 L44 25 L36 39 L24 39 Z', 0xFFB4CCDF);
    k.line('M24 5 L10 29 M24 5 L38 29 M4 25 L15 29 L33 29 L44 25 L36 39', 0xFF8FB0C9, 1.2);
    k.line('M3 40 C7 36.6 11 36.6 15 40 C19 43.4 23 43.4 27 40 C31 36.6 35 36.6 39 40 C41 41.6 43 42.2 45 42', _sky, 3.2);
    k.line('M9 45.4 C12 43.4 15 43.8 18 45.6 M28 45.8 C31 43.8 34 43.8 37 45.6', _skyDeep, 2);
  },
  'ladybug': (k) {
    k.line('M12 24 L6 21 M11 31 L5 32 M36 24 L42 21 M37 31 L43 32 M19 11 C18 7 15 6 13 6 M29 11 C30 7 33 6 35 6', _ink, 1.9);
    k.oval(24, 14.4, 8.4, 6.6, _ink);
    k.oval(24, 28.4, 14.6, 15.4, _red);
    k.clipped('M24 13 C33 13 38.6 20 38.6 28.4 C38.6 37 32 43.8 24 43.8 L24 13 Z', () => k.oval(26, 28.4, 14.6, 15.4, _redDeep));
    k.line('M24 13.6 L24 43.4', _ink, 1.9);
    for (final (x, y, r) in const [(17.0, 23.0, 2.8), (31.0, 23.0, 2.8), (15.6, 32.0, 2.5), (32.4, 32.0, 2.5), (20.2, 38.0, 2.0), (27.8, 38.0, 2.0)]) {
      k.dot(x, y, r, _ink);
    }
    k.dot(20.6, 12.4, 1.5, _white);
    k.dot(27.4, 12.4, 1.5, _white);
  },
  'gift': (k) {
    k.box(8, 21, 32, 22, 3, _red);
    k.box(27, 21, 13, 22, 3, _redDeep);
    k.box(20, 21, 8, 22, 0, _gold);
    k.box(5.4, 14.4, 37.2, 8.4, 2.6, _red);
    k.box(27, 14.4, 15.6, 8.4, 2.6, _redDeep);
    k.box(19.6, 14.4, 8.8, 8.4, 0, 0xFFFFCB66);
    k.line('M24 13.6 C17 14 10.6 11 13 6.6 C15.6 2.6 22 7 24 13.6 C26 7 32.4 2.6 35 6.6 C37.4 11 31 14 24 13.6 Z', _gold, 3.2);
    k.dot(24, 13, 3, _goldDeep);
  },
  'tree': (k) {
    k.box(21, 38, 6, 8, 1.4, _woodDeep);
    k.fill('M24 21 L41 39 C30 42.6 18 42.6 7 39 Z', _greenDeep);
    k.fill('M24 13 L37 29 C28.6 32 19.4 32 11 29 Z', 0xFF2F8557);
    k.fill('M24 5 L33 19 C27 21.6 21 21.6 15 19 Z', _green);
    k.line('M14 26 C21 29 28 27 33 22.6 M11 36 C21 39.6 31 37 37 32.6', _gold, 1.7);
    k.dot(19, 32, 2.2, _red);
    k.dot(29.6, 34.6, 2.2, _sky);
    k.dot(26.6, 24.4, 1.9, _red);
    k.dot(21, 17.6, 1.7, _gold);
    k.fill('M24 0.6 L25.7 4.4 L29.8 4.8 L26.7 7.6 L27.6 11.6 L24 9.5 L20.4 11.6 L21.3 7.6 L18.2 4.8 L22.3 4.4 Z', _gold);
  },
  'chest': (k) {
    k.fill('M6 21 C6 11 13 8 24 8 C35 8 42 11 42 21 Z', _wood);
    k.fill('M30 8.4 C37.6 9.6 42 13 42 21 L33 21 C33.6 15 32.6 11 30 8.4 Z', 0xFF9B6031);
    k.box(6, 23, 36, 18, 2.6, _wood);
    k.box(30, 23, 12, 18, 2.6, 0xFF9B6031);
    k.box(4.6, 19.4, 38.8, 5, 2, _gold);
    k.box(10, 8.8, 4, 32, 1, _goldDeep);
    k.box(34, 8.8, 4, 32, 1, _goldDeep);
    k.box(19.6, 18.4, 8.8, 10.4, 2.4, 0xFFFFCB66);
    k.dot(24, 22.4, 1.8, _woodDeep);
    k.line('M24 22.6 L24 25.6', _woodDeep, 1.7);
  },
  'notebook': (k) {
    k.box(8, 5, 27, 37, 4, _skyDeep);
    k.box(13, 5, 22, 37, 3, _sky);
    k.box(17, 11, 14, 8, 2, _cream);
    k.line('M20 15 L28 15', _skyDeep, 1.8);
    k.line('M6 12 L11 12 M6 20 L11 20 M6 28 L11 28 M6 36 L11 36', 0xFFB9C6D2, 2.4);
    k.at(35, 30, () {
      k.box(-3, -14, 6, 20, 1, _gold);
      k.box(0.6, -14, 2.4, 20, 0, _goldDeep);
      k.box(-3, -18, 6, 4.6, 1.8, _pink);
      k.fill('M-3 6 L3 6 L0 13 Z', _cream);
      k.fill('M-1.2 10.2 L1.2 10.2 L0 13 Z', _ink);
    }, turn: 0.5);
  },
  'quill': (k) {
    k.fill('M12 33 L30 33 L33 41 C33 45 9 45 9 41 Z', _skyDeep);
    k.box(13, 28.6, 16, 5, 1.6, _ink);
    k.line('M20 31 C23 21 29 12 40 5', _woodDeep, 2);
    k.fill('M42 3 C44 14 37 25 24 27 C23 18 29 6 42 3 Z', _cream);
    k.fill('M42 3 C44 14 37 25 24 27 C29 18 35 10 42 3 Z', _shade);
    k.line('M23 28 C28 18 34 10 41 4', 0xFF8FB0C9, 1.4);
    k.line('M14 38.4 L20 38.4', 0xFF9BD0F2, 1.8);
  },
  'flag': (k) {
    k.line('M12 5 L12 45', _woodDeep, 3.2);
    k.dot(12, 4.8, 2.6, _gold);
    const cloth = 'M13.6 7 C21 3 28 12 41 7 L41 28 C28 33 21 24 13.6 28 Z';
    k.fill(cloth, _green);
    k.clipped(cloth, () => k.fill('M30 4 L42 4 L42 32 L30 32 C33 24 33 14 30 4 Z', _greenDeep));
    k.line('M20.6 17.4 L25.4 22 L34 12.6', _white, 3.4);
  },
  'clock': (k) {
    k.line('M13 40 L9 45 M35 40 L39 45', _ink, 3.4);
    k.oval(11, 11.4, 6, 4.4, _gold, -0.75);
    k.oval(37, 11.4, 6, 4.4, _goldDeep, 0.75);
    k.line('M24 9 L24 5 M20.4 4.6 L27.6 4.6', _ink, 2.6);
    k.dot(24, 27, 17, _red);
    k.dot(24, 27, 12.8, _cream);
    k.line('M24 27 L24 18.6 M24 27 L30 30.4', _ink, 2.6);
    k.dot(24, 27, 2, _red);
    k.line('M24 16.2 L24 16.8 M24 37.2 L24 37.8 M13.2 27 L13.8 27 M34.2 27 L34.8 27', 0xFFC9A98A, 1.7);
  },
  'rocket': (k) {
    k.at(25, 22, () {
      k.fill('M-4 15 C-6 21 -2 23 0 28 C2 23 6 21 4 15 Z', 0xFFF29A3A);
      k.fill('M-2 15 C-3 19 -1 20 0 23.6 C1 20 3 19 2 15 Z', 0xFFFFD978);
      k.fill('M-8 3 L-14 13 L-6 14 Z', _red);
      k.fill('M8 3 L14 13 L6 14 Z', _redDeep);
      k.fill('M0 -20 C8 -12 10 2 6 16 L-6 16 C-10 2 -8 -12 0 -20 Z', _white);
      k.fill('M0 -20 C8 -12 10 2 6 16 L1 16 C5 3 5 -10 0 -20 Z', _shade);
      k.fill('M0 -20 C3.4 -16.6 5.7 -12.6 7 -8.4 L-7 -8.4 C-5.7 -12.6 -3.4 -16.6 0 -20 Z', _red);
      k.dot(0, -1, 4.4, _skyDeep);
      k.dot(-0.4, -1.4, 2.8, 0xFF9BD0F2);
    }, turn: 0.7);
  },
  'flame': (k) {
    k.fill('M25 3 C28 12 39 17 39 30 C39 39 32 45 24 45 C16 45 9 39 9 30 C9 23 13 20 15 14 C18 17 19 19 19.6 21 C23 16 25 10 25 3 Z', 0xFFF07B2B);
    k.fill('M25 3 C28 12 39 17 39 30 C39 39 32 45 24 45 C35 37 33 20 25 3 Z', 0xFFD9551C);
    k.fill('M25 21 C26 27 32 29 32 36 C32 41 28.6 44 24 44 C19.4 44 16 41 16 36 C16 32 18.6 31 19.6 27.6 C21.6 29 22.4 30 22.6 31.4 C24.4 28.6 25.2 25 25 21 Z', 0xFFFFD36B);
  },
  'cards': (k) {
    k.at(18, 25, () => k.box(-10, -15, 20, 30, 3.4, _violetDeep), turn: -0.32);
    k.at(23, 24, () => k.box(-10, -15, 20, 30, 3.4, _violet), turn: -0.08);
    k.at(28.6, 25, () {
      k.box(-10.4, -15.4, 20.8, 30.8, 3.6, _shade);
      k.box(-10, -15, 19.6, 29.6, 3.4, _white);
      k.line('M-5.6 -8.6 L2 -8.6 M-5.6 -4 L4.8 -4', 0xFF9FB2C4, 2);
      k.line('M-4.4 4.6 L-0.8 8.2 L5 1.4', _green, 3.2);
    }, turn: 0.16);
  },
  'cap': (k) {
    k.fill('M12 23 L36 23 L36 34 C30 40 18 40 12 34 Z', 0xFF3C4A86);
    k.fill('M26 23 L36 23 L36 34 C33.6 36.4 30 37.8 26 38.3 Z', 0xFF2B3768);
    k.fill('M24 9 L46 19.6 L24 30 L2 19.6 Z', 0xFF5265B0);
    k.fill('M24 9 L46 19.6 L24 30 Z', 0xFF43549A);
    k.line('M24 19.6 L40 23 L40 34', _gold, 2);
    k.fill('M37.6 33 L42.4 33 L43.4 42 L36.6 42 Z', _gold);
    k.dot(24, 19.4, 2, _gold);
  },
  'trophy': (k) {
    k.line('M13 11 C3 10 5 24 15 25 M35 11 C45 10 43 24 33 25', _goldDeep, 3.2);
    k.box(15, 41, 18, 4.6, 1.8, _woodDeep);
    k.box(18.6, 37.4, 10.8, 4.4, 1.2, _wood);
    k.box(22, 28, 4, 10, 0, _goldDeep);
    k.fill('M12 5 L36 5 L35 18 C34.4 27 30 32 24 32 C18 32 13.6 27 13 18 Z', _gold);
    k.fill('M28 5 L36 5 L35 18 C34.4 27 30 32 24 32 C29 27 29.4 15 28 5 Z', _goldDeep);
    k.box(10.4, 3, 27.2, 4.2, 2.1, 0xFFFFCB66);
    k.fill('M23 12 L24.8 16 L29 16.4 L25.8 19.2 L26.8 23.4 L23 21.2 L19.2 23.4 L20.2 19.2 L17 16.4 L21.2 16 Z', _cream);
  },
  'compass': (k) {
    k.ring(24, 6, 3, _goldDeep, 2.4);
    k.dot(24, 27, 18, _goldDeep);
    k.dot(24, 26.4, 17, _gold);
    k.dot(24, 26.4, 13, _cream);
    k.line('M24 15.6 L24 16.6 M24 36.2 L24 37.2 M13.2 26.4 L14.2 26.4 M33.8 26.4 L34.8 26.4', 0xFFC9A98A, 1.9);
    k.fill('M32 18.4 L26.4 28.8 L21.6 24 Z', _red);
    k.fill('M16 34.4 L26.4 28.8 L21.6 24 Z', _skyDeep);
    k.dot(24, 26.4, 1.8, _white);
  },
  'calendar': (k) {
    k.box(6, 8, 36, 35, 5, _shade);
    k.box(6, 8, 35, 34, 5, _white);
    k.fill('M6 18 L6 13 C6 10 8 8 11 8 L37 8 C40 8 42 10 42 13 L42 18 Z', _red);
    k.line('M15 5 L15 11 M33 5 L33 11', _ink, 3);
    for (final (x, y) in const [(14.0, 24.0), (24.0, 24.0), (34.0, 24.0), (14.0, 32.0), (34.0, 32.0)]) {
      k.box(x - 2.6, y - 2.4, 5.2, 4.8, 1.4, 0xFFBFD0DE);
    }
    k.fill('M24 27.6 L25.8 31.4 L30 31.8 L26.9 34.6 L27.8 38.8 L24 36.6 L20.2 38.8 L21.1 34.6 L18 31.8 L22.2 31.4 Z', _gold);
  },
  'sun': (k) {
    for (var i = 0; i < 8; i++) {
      k.at(24, 24, () => k.line('M0 -15.6 L0 -20', i.isEven ? _gold : 0xFFF29A3A, 3.6), turn: i * pi / 4);
    }
    k.dot(24, 24, 11.6, _goldDeep);
    k.dot(23.4, 23.4, 10.8, 0xFFFFCB57);
    k.dot(20.2, 22.4, 1.4, _woodDeep);
    k.dot(27.4, 22.4, 1.4, _woodDeep);
    k.line('M20.4 26.4 C22 28.6 25.6 28.6 27.2 26.4', _woodDeep, 1.6);
  },
  'comet': (k) {
    k.fill('M28 21 L4 40 L23 30 Z', 0xFFF7C96B);
    k.fill('M26 15 L6 25 L22 22 Z', 0xFFFBE0A6);
    k.fill('M31 26 L18 45 L36 30 Z', 0xFFF29A3A);
    k.fill('M31 4 L35.2 12.4 L44.4 13.4 L37.6 19.8 L39.6 29 L31 24.4 L22.4 29 L24.4 19.8 L17.6 13.4 L26.8 12.4 Z', _gold);
    k.fill('M31 4 L35.2 12.4 L44.4 13.4 L37.6 19.8 L39.6 29 L31 24.4 Z', _goldDeep);
    k.line('M27.6 15.2 L29.2 11.6', _cream, 1.8);
  },
};

List<String> get artIds => [..._art.keys];

void paintArt(Canvas canvas, String id, Rect box) {
  final draw = _art[id];
  if (draw == null) return;
  canvas.save();
  canvas.translate(box.left, box.top);
  canvas.scale(box.width / 48, box.height / 48);
  draw(Pen(canvas));
  canvas.restore();
}

class ArtPainter extends CustomPainter {
  const ArtPainter(this.id, {this.mask});
  final String id;
  final Color? mask;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final flat = mask;
    if (flat == null) return paintArt(canvas, id, box);
    canvas.saveLayer(box.inflate(size.width * 0.2), Paint()..colorFilter = ColorFilter.mode(flat, BlendMode.srcIn));
    paintArt(canvas, id, box);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ArtPainter old) => old.id != id || old.mask != mask;
}

class Art extends StatelessWidget {
  const Art(this.id, {super.key, this.size = 48, this.mask});
  final String id;
  final double size;
  final Color? mask;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: ArtPainter(id, mask: mask));
}
