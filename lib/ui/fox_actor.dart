import 'dart:math';
import 'dart:ui';

import 'fox.dart';

sealed class FoxTask {
  const FoxTask();
}

class FoxGo extends FoxTask {
  const FoxGo(this.x, {this.run = false, this.push = false, this.within});
  final double x;
  final bool run;
  final bool push;
  final double? within;
}

class FoxLeap extends FoxTask {
  const FoxLeap(this.x, this.y, {this.landed});
  final double x;
  final double y;
  final void Function()? landed;
}

class FoxHop extends FoxTask {
  const FoxHop({this.high = 16});
  final double high;
}

class FoxDo extends FoxTask {
  const FoxDo(this.mode, this.seconds);
  final FoxMode mode;
  final double seconds;
}

class FoxFace extends FoxTask {
  const FoxFace(this.right);
  final bool right;
}

class FoxTread extends FoxTask {
  const FoxTread(this.seconds, {this.right = true});
  final double seconds;
  final bool right;
}

const _blendTime = 0.3;
const _turnTime = 0.2;
const _hopTime = 0.78;

class FoxActor {
  FoxActor({this.scale = 1, this.x = 0}) {
    foxPose(shown, FoxMode.sit, 0);
    _from.copy(shown);
  }

  double scale;
  double x;
  double y = 0;
  double lift = 0;
  double phase = 0;
  double speed = 0;
  double drift = 0;
  double facing = 1;
  FoxMode mode = FoxMode.sit;
  FoxMode rest = FoxMode.sit;
  double time = 0;
  final FoxPose shown = FoxPose();
  final FoxPose _from = FoxPose();
  final FoxPose _aim = FoxPose();
  final FoxBrush _brush = FoxBrush();
  final List<FoxTask> _tasks = [];
  double _spent = 0;
  double _blend = 1;
  double _gait = 0;
  double _amount = 0;
  bool _right = true;
  double _startX = 0, _startY = 0;
  double _limit = 0;

  FoxTask? get task => _tasks.firstOrNull;

  bool get busy => _tasks.isNotEmpty;

  bool get settled => _tasks.isEmpty && _blend >= 1 && speed == 0;

  double get walkSpeed => 34 * scale;

  double get runSpeed => 122 * scale;

  bool get right => _right;

  void add(FoxTask task) {
    if (_tasks.isEmpty) _begin();
    _tasks.add(task);
  }

  void play(Iterable<FoxTask> tasks) {
    _tasks.clear();
    _begin();
    _tasks.addAll(tasks);
    if (_tasks.isEmpty) _turnInto(rest);
  }

  void _begin() {
    _spent = 0;
    _startX = x;
    _startY = y;
    _limit = 0;
  }

  void place(double nextX, double nextY, FoxMode next, {bool? right}) {
    _tasks.clear();
    _begin();
    x = nextX;
    y = nextY;
    lift = 0;
    speed = 0;
    if (right != null) {
      _right = right;
      facing = right ? 1 : -1;
    }
    mode = rest = next;
    time = 0.9;
    _blend = 1;
    foxPose(shown, next, time);
  }

  void _turnInto(FoxMode next) {
    if (next == mode) return;
    _from.copy(shown);
    mode = next;
    time = 0;
    _blend = 0;
  }

  void _finish() {
    _tasks.removeAt(0);
    _begin();
    if (_tasks.isEmpty) _turnInto(rest);
  }

  void advance(double dt) {
    final step = dt.clamp(0.0, 0.1);
    time += step;
    _spent += step;
    switch (task) {
      case final FoxGo go:
        _go(go, step);
      case final FoxTread tread:
        _right = tread.right;
        speed = step > 0 ? min(drift / step, runSpeed * 1.6) : 0;
        _turnInto(FoxMode.run);
        _stride(speed * step, false, step);
        if (_spent >= tread.seconds) {
          speed = 0;
          _finish();
        }
      case final FoxLeap leap:
        _fly(leap.x, leap.y, 26, leap.landed);
      case final FoxHop hop:
        _fly(_startX, _startY, hop.high, null);
      case final FoxDo act:
        _turnInto(act.mode);
        if (_spent >= act.seconds) _finish();
      case final FoxFace face:
        _right = face.right;
        if ((facing - (_right ? 1 : -1)).abs() < 0.01) _finish();
      case null:
        break;
    }
    final aim = _right ? 1.0 : -1.0;
    if (facing != aim) facing = (facing + (aim - facing).sign * step * 2 / _turnTime).clamp(-1.0, 1.0);
    _pose(step);
  }

  void _go(FoxGo go, double step) {
    final left = go.x - x;
    if (left.abs() < 0.4) {
      speed = 0;
      x = go.x;
      return _finish();
    }
    _right = left > 0;
    if (facing * left.sign <= 0) {
      _turnInto(FoxMode.stand);
      return;
    }
    if (_limit == 0) {
      final base = go.run ? runSpeed : walkSpeed;
      final within = go.within;
      _limit = within == null ? base : max(base, left.abs() / within * 1.25);
    }
    _turnInto(go.push ? FoxMode.push : FoxMode.run);
    final pull = go.run ? _limit * 4.5 : _limit * 5;
    speed = min(min(_limit, speed + pull * step), sqrt(2 * pull * left.abs()) + 2 * scale);
    final move = min(left.abs(), speed * step);
    x += move * left.sign;
    _stride(move, go.push, step);
  }

  void _stride(double move, bool push, double step) {
    final wanted = push ? 0.0 : ((speed - walkSpeed * 1.25) / (runSpeed * 0.62 - walkSpeed * 1.25)).clamp(0.0, 1.0);
    _gait += (wanted - _gait) * min(1.0, step * 10);
    _amount = (speed / (walkSpeed * 0.8)).clamp(0.35, 1.0);
    phase += move / (scale * strideOf(_gait) * _amount);
  }

  void _fly(double toX, double toY, double high, void Function()? landed) {
    if (speed > 0) speed = 0;
    final far = (toX - _startX).abs();
    if (far > 24 * scale) _right = toX > _startX;
    final length = _hopTime + min(0.34, ((toY - _startY).abs() + far) / (scale * 520));
    final u = (_spent / length).clamp(0.0, 1.0);
    _turnInto(FoxMode.jump);
    time = u;
    final air = u <= 0.22 ? 0.0 : (u >= 0.8 ? 1.0 : (u - 0.22) / 0.58);
    x = _startX + (toX - _startX) * air;
    final top = max(_startY, toY) + high * scale;
    final up = top - _startY, down = top - toY;
    final peak = sqrt(up) / (sqrt(up) + sqrt(down));
    final fall = (air - peak) / (air < peak ? peak : 1 - peak);
    y = top - (air < peak ? up : down) * fall * fall;
    if (air >= 1 && landed != null && !_told) {
      _told = true;
      landed();
    }
    if (u >= 1) {
      y = toY;
      _told = false;
      _finish();
    }
  }

  bool _told = false;

  void _pose(double step) {
    foxPose(_aim, mode, time, phase: phase, gait: _gait, amount: _amount);
    if (task is! FoxGo && task is! FoxTread) _gait += -_gait * min(1.0, step * 10);
    if (_blend < 1) {
      _blend = min(1, _blend + step / (mode == FoxMode.jump ? 0.14 : (mode == FoxMode.run || mode == FoxMode.push ? 0.18 : (mode == FoxMode.sleep || _from.v.last > 0.5 ? 0.55 : _blendTime))));
      shown.blend(_from, _aim, _blend * _blend * (3 - 2 * _blend));
    } else {
      shown.copy(_aim);
    }
  }

  Offset get top => Offset(x + facing * (shown.head.dx - foxCenter) * scale, (shown.head.dy - 14 - foxGround) * scale);

  void paint(Canvas canvas, double ground, {String outfit = '', bool gift = false, double shiftX = 0}) {
    canvas.save();
    canvas.translate(x + shiftX, ground - y);
    final width = facing.abs() < 0.1 ? (facing < 0 ? -0.1 : 0.1) : facing;
    canvas.scale(width * scale * (1 - shown.squash), scale * (1 + shown.squash));
    canvas.translate(-foxCenter, -foxGround);
    _brush.paint(canvas, shown, outfit: outfit, gift: gift);
    canvas.restore();
  }
}
