import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/app_controller.dart';
import '../data/session_items.dart';
import '../domain/pet_mood.dart';
import 'awake.dart';
import 'fox.dart';
import 'fox_actor.dart';
import 'gift_sheet.dart';
import 'theme.dart';

const double petRoom = 38;
const double _scale = 0.76;
const double _sink = 46;
const double _ground = 76;
const _hideTime = 0.18;
const _showTime = 0.38;
const _boutLimit = 14;

class _Rig extends ChangeNotifier {
  final FoxActor fox = FoxActor(scale: _scale, x: -1);
  double depth = 1;
  double joy = 0;
  bool leaving = false;
  bool gift = false;
  String outfit = '';

  void changed() => notifyListeners();

  bool get touchable => depth < 0.5 && !leaving;

  Rect get body => Rect.fromLTRB(fox.x - 22, _ground - fox.y - 44, fox.x + 22, _ground);
}

class SeasonPet extends StatefulWidget {
  const SeasonPet({super.key, required this.app, required this.pages, required this.moving});
  final AppController app;
  final GlobalKey pages;
  final ValueNotifier<bool> moving;

  static double height(double bar) => _ground + bar;

  @override
  State<SeasonPet> createState() => SeasonPetState();
}

class SeasonPetState extends State<SeasonPet> with SingleTickerProviderStateMixin, Awake {
  late final Ticker _ticker;
  late final Random _random = Random(widget.app.clock.value.today.millisecondsSinceEpoch);
  late final Listenable _sources;
  final _Rig _rig = _Rig();
  Duration _before = Duration.zero;
  Timer? _timer;
  double _width = 0;
  bool _shown = false;
  bool _greeted = false;
  int _bouts = 0;
  late PetFacts _facts;
  PetCue? _cue;
  VoidCallback? _after;

  FoxActor get _fox => _rig.fox;

  @visibleForTesting
  double get depth => _rig.depth;

  @visibleForTesting
  FoxMode get mode => _fox.mode;

  @visibleForTesting
  Offset get place => (context.findRenderObject()! as RenderBox).localToGlobal(Offset(_fox.x, _ground - 16));

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _facts = _factsNow();
    final store = widget.app.store;
    _sources = Listenable.merge([store.topics, store.deadlines, store.results]);
    _sources.addListener(_noticed);
    widget.moving.addListener(_moved);
    widget.app.tab.addListener(_switched);
    store.season.addListener(_dress);
    widget.app.clock.addListener(_dress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dress();
    if (!motion) _settleStill();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sources.removeListener(_noticed);
    widget.moving.removeListener(_moved);
    widget.app.tab.removeListener(_switched);
    widget.app.store.season.removeListener(_dress);
    widget.app.clock.removeListener(_dress);
    _ticker.dispose();
    _rig.dispose();
    super.dispose();
  }

  PetFacts _factsNow() {
    final store = widget.app.store;
    return PetFacts.of(topics: store.topics.value, deadlines: store.deadlines.value, results: store.results.value);
  }

  void _noticed() {
    final next = _factsNow();
    _cue = petCue(_facts, next) ?? _cue;
    _facts = next;
    if (_cue == null) return;
    if (!motion) return _settleStill();
    if (awake) _plan(const Duration(milliseconds: 260));
  }

  FoxMode get _restMode {
    final app = widget.app;
    final (:today, :minute) = app.clock.value;
    final model = app.store.prefs.value.activeTeacher.isEmpty ? app.model.value : null;
    final exam = model == null ? null : upcomingSession(model, today, minute).where((x) => x.lesson.lesson.kind == 'exam').firstOrNull;
    return switch (petMood(minute: minute, today: today, exam: exam?.date, results: app.store.results.value)) {
      PetMood.sleepy => FoxMode.sleep,
      PetMood.study => FoxMode.read,
      PetMood.sorry => FoxMode.sad,
      PetMood.calm => FoxMode.sit,
    };
  }

  void _dress() {
    final log = widget.app.store.season.value;
    final outfit = log.outfitFor(context.pal.season);
    final gift = log.giftWaits(widget.app.clock.value.today);
    if (outfit == _rig.outfit && gift == _rig.gift) return;
    _rig
      ..outfit = outfit
      ..gift = gift
      ..changed();
  }

  @override
  void awakeChanged() {
    if (awake) {
      _bouts = 0;
      _plan(const Duration(milliseconds: 1100));
      return;
    }
    _timer?.cancel();
    _ticker.stop();
    _after = null;
    if (_width > 0) {
      _rig.joy = 0;
      _fox.place(_fox.x, 0, _fox.rest);
    }
  }

  void _settleStill() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || motion) return;
      _timer?.cancel();
      _ticker.stop();
      _fox.place(_width * 0.8, 0, _restMode, right: true);
      _shown = !widget.moving.value && _free();
      _rig
        ..joy = 0
        ..leaving = !_shown
        ..depth = _shown ? 0 : 1
        ..changed();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _moved() {
    if (!motion) return _settleStill();
    if (!awake) return;
    if (widget.moving.value) {
      _hide();
    } else {
      _bouts = 0;
      _plan(const Duration(milliseconds: 500));
    }
  }

  void _switched() {
    if (!motion) return _settleStill();
    if (!awake) return;
    _bouts = 0;
    _hide();
    _plan(const Duration(milliseconds: 420));
  }

  void _plan([Duration? wait]) {
    _timer?.cancel();
    if (awake) _timer = Timer(wait ?? Duration(milliseconds: 2600 + _random.nextInt(3200)), _next);
  }

  void _run() {
    if (!awake || _ticker.isActive) return;
    _before = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = (now - _before).inMicroseconds / 1e6;
    _before = now;
    final goal = _shown ? 0.0 : 1.0;
    if (_rig.depth != goal) {
      final step = dt / (_shown ? _showTime : _hideTime);
      _rig.depth = _shown ? max(0, _rig.depth - step) : min(1, _rig.depth + step);
    }
    if (_rig.joy > 0) _rig.joy = _rig.joy + dt / 1.1 >= 1 ? 0 : _rig.joy + dt / 1.1;
    _fox.advance(dt);
    if (_fox.settled && _rig.depth == goal && _rig.joy == 0) {
      _ticker.stop();
      final after = _after;
      _after = null;
      after?.call();
      if (_shown && _timer?.isActive != true && _bouts < _boutLimit) _plan();
    }
    _rig.changed();
  }

  bool _free() {
    final pages = widget.pages.currentContext?.findRenderObject();
    final own = context.findRenderObject();
    if (pages is! RenderBox || own is! RenderBox || !pages.hasSize || !own.hasSize) return false;
    for (var x = 8.0; x < _width; x += 22) {
      for (final up in const [2.0, 14.0, 26.0, 36.0]) {
        final at = pages.globalToLocal(own.localToGlobal(Offset(x, _ground - up)));
        final result = BoxHitTestResult();
        pages.hitTest(result, position: at);
        if (result.path.any((e) => e.target is RenderParagraph || e.target is RenderDecoratedBox || e.target is RenderEditable)) return false;
      }
    }
    return true;
  }

  void _next() {
    if (!awake || widget.moving.value) return;
    if (!_free()) return _hide();
    if (!_shown) return _show();
    _bouts++;
    final cue = _cue;
    if (cue != null) return _answer(cue);
    final rest = _fox.rest = _restMode;
    if (_fox.mode != rest) return _do([FoxDo(rest, 1.4)]);
    switch (rest) {
      case FoxMode.sleep:
        _do(const [FoxDo(FoxMode.sleep, 6.8)]);
      case FoxMode.read:
        _do(const [FoxDo(FoxMode.read, 5.2)]);
      case FoxMode.sad:
        _do(const [FoxDo(FoxMode.sad, 5.2)]);
      default:
        _idle();
    }
  }

  void _idle() {
    final roll = _random.nextInt(100);
    if (!_greeted) {
      _greeted = true;
      return _do(const [FoxDo(FoxMode.wave, 1.7)]);
    }
    if (roll < 46) return _stroll();
    if (roll < 72) return _do(const [FoxDo(FoxMode.watch, 3.2)]);
    if (roll < 90) return _do(const [FoxDo(FoxMode.sit, 5.2)]);
    _do(const [FoxDo(FoxMode.sleep, 6.8)]);
  }

  void _stroll() {
    const from = 36.0;
    final to = _width - 36;
    final right = to - _fox.x, left = _fox.x - from;
    final goLeft = right < 70 || (left > 70 && _random.nextBool());
    final far = min(goLeft ? left : right, 80 + _random.nextDouble() * 170);
    _do([FoxGo(goLeft ? _fox.x - far : _fox.x + far, run: far > 130)]);
  }

  void _answer(PetCue cue) {
    _cue = null;
    _fox.rest = _restMode;
    if (cue == PetCue.failed) return _do(const [FoxDo(FoxMode.sad, 5.2)]);
    _rig.joy = 0.01;
    _do([const FoxHop(high: 15), if (cue != PetCue.ticket) const FoxHop(high: 20), const FoxDo(FoxMode.wave, 1.4)]);
  }

  void _do(List<FoxTask> tasks) {
    _fox.play(tasks);
    _run();
  }

  void _hide() {
    _after = null;
    _shown = false;
    _rig.leaving = true;
    if (_rig.depth < 1) _run();
  }

  void _show() {
    _shown = true;
    _rig.leaving = false;
    _fox.place(_fox.x, 0, _restMode);
    _run();
    _plan(Duration(milliseconds: _cue == null && _greeted ? 1800 : 460));
  }

  void _pet() {
    final waits = _rig.gift;
    HapticFeedback.lightImpact();
    widget.app.store.setSeason((log) => log.pat());
    if (!awake) {
      if (waits) unawaited(showGiftSheet(context));
      return;
    }
    _timer?.cancel();
    _bouts = 0;
    _greeted = true;
    _rig.joy = 0.01;
    _after = waits
        ? () {
            if (mounted) unawaited(showGiftSheet(context));
          }
        : null;
    _do([const FoxHop(high: 15), if (!waits) const FoxDo(FoxMode.wave, 1)]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return LayoutBuilder(builder: (context, box) {
      if (_width != box.maxWidth) {
        _width = box.maxWidth;
        _fox.place(_fox.x < 0 ? _width * 0.72 : _fox.x.clamp(36.0, max(36.0, _width - 36)), 0, _restMode);
      }
      return GestureDetector(
        behavior: HitTestBehavior.deferToChild,
        excludeFromSemantics: true,
        onTap: _pet,
        child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _PetPainter(_rig, c))),
      );
    });
  }
}

class _PetPainter extends CustomPainter {
  _PetPainter(this.rig, this.pal) : super(repaint: rig);
  final _Rig rig;
  final Pal pal;

  @override
  bool hitTest(Offset position) => rig.touchable && rig.body.contains(position);

  @override
  void paint(Canvas canvas, Size size) {
    if (rig.depth >= 1) return;
    final fox = rig.fox;
    final sunk = Curves.easeIn.transform(rig.depth) * _sink;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, -20, size.width, _ground + 4));
    fox.paint(canvas, _ground + sunk, outfit: rig.outfit, gift: rig.gift && fox.mode != FoxMode.sleep);
    if (fox.mode == FoxMode.sleep) paintDreams(canvas, Offset(fox.x + 6, _ground), fox.time, _scale, pal.muted);
    paintHearts(canvas, Offset(fox.x, _ground), rig.joy, _scale, pal.dark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PetPainter old) => old.pal != pal;
}
