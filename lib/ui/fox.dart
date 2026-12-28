import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';

enum FoxMode { stand, run, sit, sleep, wave, jump, read, sad, watch, push }

const foxCoat = 0xFFD9661B;
const foxCoatDeep = 0xFFB04C10;
const _coat = foxCoat;
const _coatDeep = foxCoatDeep;
const _bib = 0xFFFFEBD3;
const _sock = 0xFF77432C;
const _sockFar = 0xFF593021;
const _nose = 0xFF2E1B15;
const _santa = 0xFFCF3340;
const _santaDeep = 0xFFA5222E;
const _wool = 0xFF2F75B5;
const _woolLight = 0xFFCFE4F5;

const foxGround = 54.0;
const foxCenter = 31.0;
const foxTop = 58.0;

const _sole = foxGround - 2.1;
const _thigh = 5.9;
const _shin = 6.5;
const _pastern = 1.2;

const walkStride = 21.0;
const runStride = 54.0;
const _walkDuty = 0.62;
const _runDuty = 0.25;
const _walkPhase = [0.0, 0.5, 0.25, 0.75];
const _runPhase = [0.0, 0.1, 0.5, 0.6];

abstract final class _J {
  static const hipX = 0, hipY = 1, chestX = 2, chestY = 3;
  static const feet = 4;
  static const headX = 12, headY = 13, headTurn = 14;
  static const tail = 15;
  static const droop = 19, closed = 20, sad = 21, open = 22, lookX = 23, lookY = 24;
  static const lift = 25, squash = 26, book = 27, puff = 28, giftX = 29, giftY = 30, glad = 31, page = 32, arm = 33, curl = 34;
  static const size = 35;
}

class FoxPose {
  FoxPose() : v = List.filled(_J.size, 0);
  FoxPose.of(FoxPose other) : v = List.of(other.v);
  final List<double> v;

  double get lift => v[_J.lift];
  double get squash => v[_J.squash];
  Offset foot(int leg) => Offset(v[_J.feet + leg * 2], v[_J.feet + leg * 2 + 1]);
  Offset get head => Offset(v[_J.headX], v[_J.headY]);

  void copy(FoxPose other) => v.setAll(0, other.v);

  void _hip(double x, double y) {
    v[_J.hipX] = x;
    v[_J.hipY] = y;
  }

  void _chest(double x, double y) {
    v[_J.chestX] = x;
    v[_J.chestY] = y;
  }

  void _foot(int leg, double x, double up) {
    v[_J.feet + leg * 2] = x;
    v[_J.feet + leg * 2 + 1] = _sole - up;
  }

  void _head(double x, double y, [double turn = 0]) {
    v[_J.headX] = x;
    v[_J.headY] = y;
    v[_J.headTurn] = turn;
  }

  void _tail(double a, double b, double c, double d) {
    v[_J.tail] = a;
    v[_J.tail + 1] = b;
    v[_J.tail + 2] = c;
    v[_J.tail + 3] = d;
  }

  void _gift(double x, double y) {
    v[_J.giftX] = x;
    v[_J.giftY] = y;
  }

  void blend(FoxPose from, FoxPose to, double t) {
    for (var i = 0; i < _J.size; i++) {
      v[i] = from.v[i] + (to.v[i] - from.v[i]) * t;
    }
    final arc = sin(pi * t.clamp(0.0, 1.0));
    for (var leg = 0; leg < 4; leg++) {
      final i = _J.feet + leg * 2;
      final step = (to.v[i] - from.v[i]).abs();
      if (step > 0.6) v[i + 1] -= arc * min(3.2, step * 0.5);
    }
  }
}

double _ease(double t) => t <= 0 ? 0 : (t >= 1 ? 1 : t * t * (3 - 2 * t));

double _mix(double a, double b, double t) => a + (b - a) * t;

double _wave(double t) => sin(t * 2 * pi);

double _bump(double t, double from, double to) => t <= from || t >= to ? 0 : sin(pi * (t - from) / (to - from));

double strideOf(double gait) => _mix(walkStride, runStride, gait);

void _step(FoxPose p, int leg, double home, double phase, double gait, double amount) {
  final duty = _mix(_walkDuty, _runDuty, gait);
  final reach = duty * strideOf(gait) / 2 * amount;
  final at = (phase + _mix(_walkPhase[leg], _runPhase[leg], gait)) % 1;
  if (at < duty) {
    p._foot(leg, home + reach * (1 - 2 * at / duty), 0);
    return;
  }
  final q = (at - duty) / (1 - duty);
  final swing = _mix(q, _ease(q), 0.8);
  p._foot(leg, home - reach + 2 * reach * swing, sin(pi * pow(q, 0.8)) * _mix(3.6, 5.4, gait) * amount);
}

void _stand(FoxPose p) {
  p.v.fillRange(0, _J.size, 0);
  p
    .._hip(20, 38.8)
    .._chest(39, 38.3)
    .._foot(0, 19, 0)
    .._foot(1, 23, 0)
    .._foot(2, 38, 0)
    .._foot(3, 42, 0)
    .._head(45, 26, 0.03)
    .._tail(0.32, 0.16, 0.16, 0.12)
    .._gift(61, 36);
}

void _travel(FoxPose p, double phase, double gait, double amount) {
  _stand(p);
  final bob = _mix(0.9 * cos(phase * 4 * pi - 0.7), 2.4 * cos((phase - 0.42) * 4 * pi), gait) * amount;
  final pitch = gait * amount * 1.7 * sin((phase - 0.02) * 2 * pi);
  final flex = gait * amount * 2.6 * cos((phase - 0.42) * 2 * pi);
  final sway = (1 - gait) * amount;
  p
    .._hip(20 - flex, 38.8 - bob + pitch + sway * 0.5 * _wave(phase))
    .._chest(39 + flex * 0.8, 38 - bob - pitch - sway * 0.5 * _wave(phase));
  _step(p, 0, 19 - gait * 1.5, phase, gait, amount);
  _step(p, 1, 23 - gait * 1.5, phase, gait, amount);
  _step(p, 2, 38 + gait * 1.5, phase, gait, amount);
  _step(p, 3, 42 + gait * 1.5, phase, gait, amount);
  final nod = _wave(phase * 2 - 0.16) * _mix(0.8, 0.6, gait) * amount;
  p
    .._head(45.5 + gait * 3 + flex * 0.8, 26 + gait * 3 - bob * 0.7 - pitch * 0.7 + nod, 0.03 + gait * 0.1 + 0.035 * amount * _wave(phase * 2 - 0.3) + pitch * 0.012)
    .._gift(p.v[_J.headX] + 15, p.v[_J.headY] + 10);
  final low = gait * 0.3;
  double lag(int k) => _wave(phase - 0.18 - k * 0.13) * _mix(0.13, 0.17, gait) * amount;
  p._tail(0.3 - low + lag(0), 0.14 - low * 0.3 + lag(1), 0.14 - low * 0.1 + lag(2), 0.1 + lag(3));
  p.v[_J.lookX] = 1.6 * max(amount, 0.4);
}

void _sit(FoxPose p, double t) {
  p.v.fillRange(0, _J.size, 0);
  final breath = 0.5 - 0.5 * cos(t * 2 * pi / 2.6);
  p
    .._hip(21, 44.6)
    .._chest(33.4, 38.4 - breath * 0.45)
    .._foot(0, 29, 0)
    .._foot(1, 32, 0)
    .._foot(2, 38.4, 0)
    .._foot(3, 41, 0)
    .._head(37.4, 24 - breath * 0.7, 0)
    .._tail(-0.14, 0.12, 0.3, 0.44)
    .._gift(52, 46);
  p.v[_J.puff] = breath * 0.3;
}

void _blinks(FoxPose p, double t) {
  final at = t % 3.4;
  p.v[_J.closed] = max(p.v[_J.closed], max(_bump(at, 1.5, 1.68), _bump(at, 1.78, 1.94)));
}

void _swish(FoxPose p, double t, double amount) {
  for (var k = 0; k < 4; k++) {
    p.v[_J.tail + k] += _wave(t - k * 0.12) * amount * (0.6 + k * 0.2);
  }
}

void _leap(FoxPose p, double u) {
  _stand(p);
  final crouch = u < 0.2 ? _ease(u / 0.2) : (u < 0.3 ? 1 - _ease((u - 0.2) / 0.1) : (u > 0.78 ? _bump(u, 0.78, 1.0) : 0.0));
  final air = u <= 0.22 || u >= 0.8 ? 0.0 : (u - 0.22) / 0.58;
  final off = u <= 0.2 || u >= 0.82 ? 0.0 : sin(pi * (u - 0.2) / 0.62);
  final rise = air == 0 ? 0.0 : cos(pi * air) * off;
  p
    .._hip(20.6, 38.8 + crouch * 4 + rise * 3.2)
    .._chest(38.4, 38.3 + crouch * 3.4 - rise * 3.2)
    .._head(44.4 + rise, 26 + crouch * 4.4 - rise * 3, 0.03 - rise * 0.16)
    .._foot(0, 19 - rise * 5 + off * 2, off * 2 - rise * 1.6)
    .._foot(1, 23 - rise * 5 + off * 2, off * 2 - rise * 1.6)
    .._foot(2, 38 + off * 3, off * (4 + rise * 2))
    .._foot(3, 42 + off * 3, off * (4 + rise * 2))
    .._tail(0.3 - rise * 0.8, 0.16 - rise * 0.24, 0.16 - rise * 0.2, 0.12)
    .._gift(60, 37);
  p.v[_J.glad] = off;
  p.v[_J.open] = off;
  p.v[_J.lift] = 4 * air * (1 - air);
  p.v[_J.squash] = -crouch * 0.05 + off * 0.03;
}

void foxPose(FoxPose p, FoxMode mode, double t, {double phase = 0, double gait = 0, double amount = 1}) {
  switch (mode) {
    case FoxMode.stand:
      _stand(p);
      _swish(p, t * 0.7, 0.05);
      _blinks(p, t);
    case FoxMode.run:
      _travel(p, phase, gait, amount);
    case FoxMode.push:
      _travel(p, phase, 0, amount);
      p
        .._hip(19, 40.6)
        .._chest(38.4, 41)
        .._head(46.4, 31 + 0.5 * _wave(phase * 2), 0.2);
      p.v[_J.closed] = 0.35;
      p.v[_J.droop] = 0.35;
    case FoxMode.jump:
      _leap(p, t.clamp(0.0, 1.0));
    case FoxMode.sit:
      _sit(p, t);
      _swish(p, t / 2.6, 0.04);
      _blinks(p, t);
    case FoxMode.watch:
      _sit(p, t);
      final side = sin(t * 2 * pi / 3.2);
      final hold = (side * 1.8).clamp(-1.0, 1.0);
      p.v[_J.lookX] = hold * 2.2;
      p.v[_J.lookY] = -1.1;
      p.v[_J.headTurn] = hold * 0.1;
      p.v[_J.headY] -= 0.6;
      _swish(p, t / 1.6, 0.1);
      _blinks(p, t);
    case FoxMode.wave:
      _sit(p, t);
      final wag = _wave(t * 2.1);
      p
        .._foot(2, 51.4 + wag * 2.4, 21.6 - wag.abs() * 1.2)
        .._chest(33.4, 38)
        .._head(33, 23.8, -0.13 + 0.03 * wag);
      p.v[_J.arm] = 1;
      p.v[_J.open] = 0.8;
      p.v[_J.lookX] = 0.8;
      _swish(p, t * 1.4, 0.12);
      _blinks(p, t + 1);
    case FoxMode.read:
      _sit(p, t);
      final line = (t % 1.3) / 1.3;
      final breath = p.v[_J.puff];
      p
        .._hip(18, 46)
        .._chest(33.4, 43.4 - breath)
        .._foot(0, 26, 0)
        .._foot(1, 29, 0)
        .._foot(2, 43, 0)
        .._foot(3, 40, 0)
        .._head(35.6, 28.6 - breath * 1.4, 0.07)
        .._tail(-0.1, 0.1, 0.26, 0.42)
        .._gift(4, 46);
      p.v[_J.book] = 1;
      p.v[_J.lookX] = 0.9 + 1.7 * (line < 0.86 ? line / 0.86 : (1 - line) / 0.14);
      p.v[_J.lookY] = 1.5;
      p.v[_J.page] = _ease(((t % 5.2) - 4.3) / 0.7);
      _blinks(p, t);
    case FoxMode.sad:
      _sit(p, t);
      final sigh = p.v[_J.puff];
      p
        .._hip(21, 45)
        .._chest(33.6, 40.6 - sigh)
        .._head(38, 29.6 - sigh * 1.8, 0.1)
        .._tail(-0.16, 0.12, 0.04, 0.0);
      p.v[_J.droop] = 1;
      p.v[_J.sad] = 1;
      p.v[_J.lookY] = 1.4;
      p.v[_J.closed] = 0.18;
      _blinks(p, t);
    case FoxMode.sleep:
      p.v.fillRange(0, _J.size, 0);
      final breath = 0.5 - 0.5 * cos(t * 2 * pi / 3.4);
      p
        .._hip(20, 45.4 - breath * 0.5)
        .._chest(36, 46 - breath * 0.6)
        .._foot(0, 24, 0)
        .._foot(1, 27, 0)
        .._foot(2, 46, 0)
        .._foot(3, 43, 0)
        .._head(43, 42.4 - breath * 0.5, 0.1)
        .._tail(-1.5, -0.95, -0.62, -0.18)
        .._gift(5, 46);
      p.v[_J.puff] = breath;
      p.v[_J.closed] = 1;
      p.v[_J.droop] = 0.3;
      p.v[_J.curl] = 1;
  }
}

class FoxLook {
  const FoxLook({this.mode = FoxMode.sit, this.time = 0, this.phase = 0, this.gait = 0, this.outfit = '', this.gift = false});
  final FoxMode mode;
  final double time;
  final double phase;
  final double gait;
  final String outfit;
  final bool gift;
}

const _neckwear = {'scarf', 'bow', 'bandana'};

const _earLeft = 'M-13 -4 C-14.5 -12 -14 -19 -11.6 -20.4 C-8.4 -20 -3.6 -14.6 -1.6 -10 Z';
const _earRight = 'M13 -4 C14.5 -12 14 -19 11.6 -20.4 C8.4 -20 3.6 -14.6 1.6 -10 Z';
const _earLeftIn = 'M-11.4 -9 C-12 -13.6 -11.8 -16.4 -10.8 -17 C-8.8 -16.2 -6.4 -13 -5 -10.4 Z';
const _earRightIn = 'M11.4 -9 C12 -13.6 11.8 -16.4 10.8 -17 C8.8 -16.2 6.4 -13 5 -10.4 Z';

int _fade(int color, double alpha) => ((alpha.clamp(0.0, 1.0) * ((color >> 24) & 0xFF)).round() << 24) | (color & 0xFFFFFF);

void paintFoxHead(Pen k, {String outfit = '', double closed = 0, double droop = 0, double sad = 0, double open = 0, double lookX = 0, double lookY = 0, double glad = 0, double glasses = 0}) {
  if (_neckwear.contains(outfit)) _paintNeck(k, outfit);
  k.at(-7.6, -9, () => k.at(7.6, 9, () {
        k.fill(_earLeft, _coat);
        k.fill(_earLeftIn, _sock);
      }), turn: -droop * 0.62);
  k.at(7.6, -9, () => k.at(-7.6, 9, () {
        k.fill(_earRight, _coat);
        k.fill(_earRightIn, _sock);
      }), turn: droop * 0.62);
  if (outfit == 'muffs') k.line('M-13.6 -3 C-13 -17.6 13 -17.6 13.6 -3', 0xFF3F8F87, 2.8);
  k.fill('M0 -12.4 C8.6 -12.4 14.4 -6.6 15 0.6 C12 4.6 8.4 7.6 5.4 9.4 C2.4 11.4 -2.4 11.4 -5.4 9.4 C-8.4 7.6 -12 4.6 -15 0.6 C-14.4 -6.6 -8.6 -12.4 0 -12.4 Z', _coat);
  k.fill('M-15 0.6 C-10.6 -1.6 -5 -0.6 -2.6 3.4 C-1.6 5 1.6 5 2.6 3.4 C5 -0.6 10.6 -1.6 15 0.6 C12 4.6 8.4 7.6 5.4 9.4 C2.4 11.4 -2.4 11.4 -5.4 9.4 C-8.4 7.6 -12 4.6 -15 0.6 Z', _bib);
  k.dot(-9.6 + lookX * 0.4, 3.6, 2.1, 0x66F0896B);
  k.dot(9.6 + lookX * 0.4, 3.6, 2.1, 0x66F0896B);
  _paintEyes(k, closed, sad, lookX, lookY, glad);
  if (glasses > 0.05) {
    final frame = _fade(0xFF33485C, glasses);
    k.ring(-6 + lookX * 0.4, -0.6, 4.9, frame, 1.1);
    k.ring(6 + lookX * 0.4, -0.6, 4.9, frame, 1.1);
    k.at(lookX * 0.4, 0, () => k.line('M-1.4 -1.2 C-0.6 -2 0.6 -2 1.4 -1.2', frame, 1.1));
  }
  final deer = outfit == 'antlers';
  k.at(lookX * 0.7, lookY * 0.35, () {
    if (open > 0.05) {
      k.oval(0, 8, 2.1, 0.5 + 1.7 * open, 0xFF7E2B25);
      k.oval(0, 8.5 + open * 0.6, 1.2, 0.9 * open, 0xFFE98079);
    }
    k.line('M-2.6 7.2 C-1.6 8.4 -0.4 8.2 0 7 C0.4 8.2 1.6 8.4 2.6 7.2', _fade(_nose, 1 - sad), 1.1);
    if (sad > 0) k.line('M-2.2 8.7 C-1.2 7.4 1.2 7.4 2.2 8.7', _fade(_nose, sad), 1.1);
    k.oval(0, 4.4, deer ? 2.7 : 2.3, deer ? 2.2 : 1.7, deer ? 0xFFD93A3F : _nose);
  });
  _paintHat(k, outfit);
}

void _paintEyes(Pen k, double closed, double sad, double lookX, double lookY, double glad) {
  k.at(lookX, lookY * 0.6, () {
    if (glad > 0.5) {
      k.line('M-8.4 -0.2 C-7.4 -2.4 -4.8 -2.4 -3.8 -0.2 M3.8 -0.2 C4.8 -2.4 7.4 -2.4 8.4 -0.2', _nose, 1.6);
    } else if (closed > 0.62) {
      k.line('M-8.2 -0.8 C-7 0.9 -5 0.9 -3.8 -0.8 M3.8 -0.8 C5 0.9 7 0.9 8.2 -0.8', _nose, 1.5);
    } else {
      final open = 1 - max(closed, glad * 0.8) * 1.25;
      for (final x in const [-6.0, 6.0]) {
        k.oval(x, -1.2, 2.05, 2.7 * open, _nose);
        if (open > 0.5) k.dot(x + 0.7, -2.2 * open - 0.1, 0.78, 0xFFFFFFFF);
      }
    }
  });
  if (sad > 0.05) k.line('M-9 -4.4 L-4.4 -6.4 M9 -4.4 L4.4 -6.4', _fade(_sock, sad), 1.3);
}

void _paintNeck(Pen k, String id) {
  switch (id) {
    case 'scarf':
      k.fill('M3 9 L10 8 L12 21 L5 22 Z', 0xFF235C92);
      k.line('M5.6 17.4 L11 16.6', _woolLight, 1.7);
      k.box(-11, 7, 22, 7, 3.4, _wool);
      k.line('M-7 8 L-6 13 M-1 8 L0 13 M5 8 L6 13', _woolLight, 1.7);
    case 'bow':
      k.fill('M0 13 L-9 8.6 C-10.4 11 -10.4 15 -9 17.4 Z', _santa);
      k.fill('M0 13 L9 8.6 C10.4 11 10.4 15 9 17.4 Z', _santaDeep);
      k.dot(0, 13, 2.6, _santa);
      k.dot(-6.4, 13, 0.9, 0xFFFFFFFF);
      k.dot(6.4, 13, 0.9, 0xFFFFFFFF);
    case 'bandana':
      k.fill('M-11 7 L11 7 L1 20 C0.4 20.8 -0.4 20.8 -1 20 Z', 0xFF2F8F83);
      k.dot(-4, 12.4, 0.9, 0xFFFFFFFF);
      k.dot(4, 12.4, 0.9, 0xFFFFFFFF);
      k.dot(0, 16, 0.9, 0xFFFFFFFF);
  }
}

void _paintHat(Pen k, String id) {
  switch (id) {
    case 'santa':
      k.fill('M-9 -12 C-8 -21 -2 -27.4 5 -26.4 C11 -25.6 15 -22 16.4 -17.6 C12.6 -19 9.6 -18.8 8 -17.4 L9 -12 Z', _santa);
      k.fill('M5 -26.4 C11 -25.6 15 -22 16.4 -17.6 C12.6 -19 9.6 -18.8 8 -17.4 L9 -12 L4 -12 C5.4 -17 6 -22 5 -26.4 Z', _santaDeep);
      k.box(-10.6, -14.6, 21.2, 5.6, 2.8, 0xFFC6D6E2);
      k.box(-10.6, -15, 21.2, 5, 2.5, 0xFFFFFFFF);
      k.dot(16.6, -16.4, 3.5, 0xFFC6D6E2);
      k.dot(16.3, -16.8, 3, 0xFFFFFFFF);
    case 'beanie':
      k.fill('M-9.6 -10 C-9.6 -24 9.6 -24 9.6 -10 Z', _wool);
      k.line('M-5 -12 C-5 -16 -3.6 -19 -2 -20 M5 -12 C5 -16 3.6 -19 2 -20', 0xFF235C92, 1.6);
      k.box(-10.6, -13.4, 21.2, 5.2, 2.4, _woolLight);
      k.line('M-6.6 -12.4 L-6.6 -9.4 M-2.2 -12.4 L-2.2 -9.4 M2.2 -12.4 L2.2 -9.4 M6.6 -12.4 L6.6 -9.4', 0xFF8DB9DD, 1.3);
      k.dot(0, -22.6, 3.7, 0xFF8DB9DD);
      k.dot(-0.4, -23, 3, 0xFFFFFFFF);
    case 'antlers':
      const left = 'M-4.4 -11 C-5 -16.4 -8 -20 -8.8 -25.6 M-6.6 -18 C-10 -18.6 -12.8 -20.6 -13.8 -23.4 M-7.4 -20.6 C-5 -21.6 -4 -23.4 -4 -25.4';
      const right = 'M4.4 -11 C5 -16.4 8 -20 8.8 -25.6 M6.6 -18 C10 -18.6 12.8 -20.6 13.8 -23.4 M7.4 -20.6 C5 -21.6 4 -23.4 4 -25.4';
      k.line(left, 0xFF8A5A33, 2.5);
      k.line(right, 0xFF8A5A33, 2.5);
      k.line('M-8.6 -11 C-4 -13.4 4 -13.4 8.6 -11', _santa, 2.4);
    case 'muffs':
      k.dot(-14, 0, 4.7, 0xFF2C6F69);
      k.dot(14, 0, 4.7, 0xFF2C6F69);
      k.dot(-14.4, -0.3, 3.6, 0xFF6CC2B8);
      k.dot(14.4, -0.3, 3.6, 0xFF6CC2B8);
    case 'flower':
      k.fill('M10 -11 C13 -15 18 -15 20 -12 C17 -8.6 13 -8.6 10 -11 Z', 0xFF4AA56B);
      paintBlossom(k, 8.4, -12, 3.6, 0xFFF08DB2, 0xFFFFD36B);
    case 'wreath':
      k.line('M-10.6 -8 C-6 -14 6 -14 10.6 -8', 0xFF3E9B63, 2.6);
      paintBlossom(k, -9.4, -9.4, 2.6, 0xFFF7C6D8, 0xFFFFD36B);
      paintBlossom(k, -4.4, -12.6, 2.8, 0xFFB79CF0, 0xFFFFF0B8);
      paintBlossom(k, 1.4, -13.2, 3, 0xFFF08DB2, 0xFFFFD36B);
      paintBlossom(k, 6.8, -11.6, 2.7, 0xFFFFFFFF, 0xFFFFC23D);
      paintBlossom(k, 10.8, -8, 2.3, 0xFFB79CF0, 0xFFFFF0B8);
  }
}

const _tailWidths = [2.6, 3.9, 5.4, 6.3, 6.3];
const _tailLengths = [6.4, 6.6, 6.8, 6.6];
final _tailPieces = [for (var i = 0; i < 4; i++) _piece(i, 0)];
final _tailInner = [for (var i = 0; i < 4; i++) _piece(i, 0.9)];

Path _piece(int i, double inset) {
  final a = _tailWidths[i] - inset, b = _tailWidths[i + 1] - inset, far = _tailLengths[i];
  return Path()..addPolygon([Offset(0, -a), Offset(far, -b), Offset(far, b), Offset(0, a)], true);
}

class FoxBrush {
  final Paint _bone = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  final Paint _flat = Paint()..isAntiAlias = true;

  void _limb(Canvas canvas, Offset a, Offset b, double width, int color) => canvas.drawLine(
      a,
      b,
      _bone
        ..strokeWidth = width
        ..color = Color(color));

  void _leg(Pen k, Offset top, Offset sole, double bend, int upper, int lower, [double stretch = 1]) {
    final thigh = _thigh * stretch, shin = _shin * stretch;
    final foot = sole.translate(-_pastern, -0.4);
    var way = foot - top;
    final longest = thigh + shin - 0.05;
    if (way.distance > longest) way = way / way.distance * longest;
    final d = max(way.distance, 1.2);
    final along = (thigh * thigh - shin * shin + d * d) / (2 * d);
    final out = sqrt(max(0.0, thigh * thigh - along * along)) * bend;
    final dir = way / d;
    final joint = top + dir * along + Offset(dir.dy, -dir.dx) * out;
    final knee = Offset(joint.dx, min(joint.dy, foxGround - 3.5));
    final end = top + dir * d;
    _limb(k.canvas, knee, end, 4.6, lower);
    _limb(k.canvas, top, knee, 6.6, upper);
    _limb(k.canvas, knee, Offset.lerp(knee, end, 0.2)!, 5, upper);
    k.oval(end.dx + _pastern, end.dy + 0.5, 3.5, 2.05, lower);
  }

  void _tail(Pen k, FoxPose p, Offset root) {
    final v = p.v;
    final canvas = k.canvas;
    canvas.save();
    canvas.translate(root.dx, root.dy);
    canvas.rotate(pi);
    final curl = v[_J.curl];
    if (curl > 0 && curl < 1) canvas.scale(1 - 0.62 * sin(pi * curl));
    for (final shade in const [true, false]) {
      canvas.save();
      for (var i = 0; i < 4; i++) {
        canvas.rotate(v[_J.tail + i]);
        final length = _tailLengths[i];
        if (shade) {
          k.dot(0, 0, _tailWidths[i], _coatDeep);
          canvas.drawPath(_tailPieces[i], _flat..color = const Color(_coatDeep));
        } else {
          k.dot(0, 0.6, _tailWidths[i] - 0.9, _coat);
          canvas.save();
          canvas.translate(0, 0.6);
          canvas.drawPath(_tailInner[i], _flat..color = const Color(_coat));
          canvas.restore();
        }
        canvas.translate(length, 0);
      }
      if (shade) {
        k.fill('M-3.4 -6.3 C3 -6.8 9.6 -4 12.6 0 C9.6 4 3 6.8 -3.4 6.3 Z', _coatDeep);
      } else {
        k.fill('M-3 -4.8 C3 -5.2 8.6 -2.6 11.2 0.2 C8.6 3.8 3 6.2 -3 5.9 Z', _coat);
        k.fill('M-1.4 -5 C3.6 -5.2 8.8 -2.6 11.4 0.2 C8.8 3.8 3.6 6.2 -1.4 6 C1.2 4.6 -1 2.8 1.4 0.6 C-1 -1.4 1.2 -3.4 -1.4 -5 Z', _bib);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  void paint(Canvas canvas, FoxPose p, {String outfit = '', bool gift = false}) {
    final k = Pen(canvas);
    final v = p.v;
    final hip = Offset(v[_J.hipX], v[_J.hipY]);
    final chest = Offset(v[_J.chestX], v[_J.chestY]);
    final head = p.head;
    final slope = (chest - hip).direction;
    final puff = v[_J.puff];
    final root = hip + Offset(cos(slope + pi) * 6 + sin(slope) * 2.6, sin(slope + pi) * 6 - cos(slope) * 2.6);
    final front = v[_J.curl] > 0.5;
    if (!front) _tail(k, p, root);
    _leg(k, hip.translate(1.6, 2.6), p.foot(1), 1, _coatDeep, _sockFar);
    _leg(k, chest.translate(0.8, 3), p.foot(3), -1, _coatDeep, _sockFar);
    _limb(canvas, hip, chest, 17.4 + puff, _coatDeep);
    _limb(canvas, chest, Offset.lerp(chest, head, 0.62)!, 13, _coatDeep);
    _limb(canvas, hip.translate(0.2, -0.7), chest.translate(0.2, -0.7), 15.8 + puff, _coat);
    _limb(canvas, chest, Offset.lerp(chest, head, 0.62)!, 11.6, _coat);
    canvas.save();
    canvas.translate(chest.dx, chest.dy);
    canvas.rotate(slope * 0.8);
    k.fill('M3 -7 C8 -5.4 9 1.4 6.4 5.4 C3.8 8.6 -2.6 8.4 -7.4 7.6 C-4 6.4 -2.6 4.4 -1.2 1.4 C-0.2 -1.6 0.4 -5 3 -7 Z', _bib);
    canvas.restore();
    k.oval(hip.dx, hip.dy + 0.6, 8.6, 8.4 + puff * 0.4, _coat);
    _leg(k, hip.translate(-1, 2.6), p.foot(0), 1, _coat, _sock);
    final raised = v[_J.feet + 5] < 44;
    if (!raised) _leg(k, chest.translate(-1.6 + 3.4 * v[_J.arm], 3), p.foot(2), -1, _coat, _sock, 1 + 0.3 * v[_J.arm]);
    if (gift) k.at(v[_J.giftX], v[_J.giftY], () => paintArt(canvas, 'gift', const Rect.fromLTWH(-8, -8, 16, 16)));
    k.at(head.dx, head.dy, () => paintFoxHead(k, outfit: outfit, closed: v[_J.closed], droop: v[_J.droop], sad: v[_J.sad], open: v[_J.open], lookX: v[_J.lookX], lookY: v[_J.lookY], glad: v[_J.glad], glasses: v[_J.book]), scale: 0.94, turn: v[_J.headTurn]);
    if (raised) _leg(k, chest.translate(-1.6 + 3.4 * v[_J.arm], 3), p.foot(2), -1, _coat, _sock, 1 + 0.3 * v[_J.arm]);
    if (front) _tail(k, p, root);
    if (v[_J.book] > 0.02) k.at(52, 47.6 + 4 * (1 - v[_J.book]), () => _book(k, v[_J.page]), scale: v[_J.book]);
  }

  void _book(Pen k, double turn) {
    k.fill('M-11.6 6.4 L-10.4 -6 C-6.6 -7.8 -2.8 -7.4 0 -5.6 C2.8 -7.4 6.6 -7.8 10.4 -6 L11.6 6.4 C7 5 3 5.2 0 6.8 C-3 5.2 -7 5 -11.6 6.4 Z', _wool);
    k.fill('M-10.2 4.6 L-9.2 -5.6 C-6 -7 -2.6 -6.6 0 -4.8 C2.6 -6.6 6 -7 9.2 -5.6 L10.2 4.6 C6.4 3.4 2.8 3.6 0 5.2 C-2.8 3.6 -6.4 3.4 -10.2 4.6 Z', 0xFFFFF6E6);
    k.line('M-7.4 -3.4 C-5.4 -4 -3.6 -3.8 -2 -3 M-7.6 -0.8 C-5.6 -1.4 -3.8 -1.2 -2 -0.4 M7.4 -3.4 C5.4 -4 3.6 -3.8 2 -3 M7.6 -0.8 C5.6 -1.4 3.8 -1.2 2 -0.4', 0xFF9A8B7A, 0.9);
    k.line('M0 -4.8 L0 5.2', 0xFFC9B9A0, 0.9);
    if (turn > 0.02 && turn < 0.98) {
      final side = cos(pi * turn);
      k.canvas.save();
      k.canvas.translate(0, -2.4 * sin(pi * turn));
      k.canvas.scale(side.abs() < 0.06 ? 0.06 : side, 1);
      k.fill('M0 -4.8 C2.6 -6.6 6 -7 9.2 -5.6 L10.2 4.6 C6.4 3.4 2.8 3.6 0 5.2 Z', 0xFFF1E3CB);
      k.canvas.restore();
    }
  }
}

final _still = FoxPose();
final _brush = FoxBrush();

void paintFox(Canvas canvas, FoxLook look) {
  foxPose(_still, look.mode, look.time, phase: look.phase, gait: look.gait);
  _brush.paint(canvas, _still, outfit: look.outfit, gift: look.gift);
}

const _heart = 'M0 4.6 C-6 0.4 -5.4 -4.4 -2.6 -4.4 C-1.2 -4.4 -0.4 -3.6 0 -2.6 C0.4 -3.6 1.2 -4.4 2.6 -4.4 C5.4 -4.4 6 0.4 0 4.6 Z';

void paintHearts(Canvas canvas, Offset at, double t, double scale, bool dark) {
  if (t <= 0 || t >= 1) return;
  final pen = Pen(canvas);
  final rise = Curves.easeOut.transform(t);
  final color = _fade(dark ? 0xFFFF8FA3 : 0xFFD8385A, 2 * (1 - t));
  for (final (dx, up, size) in const [(-26.0, 30.0, 1.1), (4.0, 44.0, 1.35), (30.0, 32.0, 1.0)]) {
    pen.at(at.dx + dx * (0.5 + 0.5 * rise) * scale, at.dy - (30 + up * rise) * scale, () => pen.fill(_heart, color), scale: size * scale);
  }
}

void paintDreams(Canvas canvas, Offset at, double t, double scale, Color color) {
  final pen = Pen(canvas);
  for (var i = 0; i < 3; i++) {
    final way = t / 2.6 - i * 0.33;
    if (way < 0) continue;
    final u = way % 1;
    pen.at(at.dx + (6 + 12 * u) * scale, at.dy - (32 + 22 * u) * scale, () => pen.line('M-3 -3 L3 -3 L-3 3 L3 3', color.withValues(alpha: sin(pi * u)).toARGB32(), 1.6), scale: (0.7 + 0.6 * u) * scale.abs());
  }
}

class FoxPainter extends CustomPainter {
  const FoxPainter(this.look);
  final FoxLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.height / 60;
    canvas.save();
    canvas.translate((size.width - 62 * scale) / 2 + 6 * scale, 5 * scale);
    canvas.scale(scale);
    paintFox(canvas, look);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FoxPainter old) => old.look.mode != look.mode || old.look.outfit != look.outfit || old.look.gift != look.gift || old.look.time != look.time || old.look.phase != look.phase;
}
