import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

abstract final class Motion {
  static const Duration press = Duration(milliseconds: 80);
  static const Duration release = Duration(milliseconds: 160);
  static const Duration fade = Duration(milliseconds: 140);
  static const Duration move = Duration(milliseconds: 200);
  static const Duration page = Duration(milliseconds: 240);
  static const Curve enter = Cubic(0.23, 1, 0.32, 1);
  static const Curve soft = Curves.easeOutCubic;
  static final SpringDescription plate = SpringDescription.withDampingRatio(mass: 1, stiffness: 620, ratio: 1);
  static final SpringDescription surface = SpringDescription.withDampingRatio(mass: 1, stiffness: 700);
  static const Tolerance rest = Tolerance(distance: 0.001, velocity: 0.03);

  static void tick() => HapticFeedback.selectionClick();
  static void done() => HapticFeedback.lightImpact();
}

class MotionPolicy {
  static bool enabled = true;
}

class MotionScope extends InheritedWidget {
  const MotionScope({super.key, required this.enabled, required super.child});
  final bool enabled;

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MotionScope>()?.enabled ?? true;

  @override
  bool updateShouldNotify(MotionScope old) => old.enabled != enabled;
}

extension MotionContext on BuildContext {
  bool get motionEnabled => MotionScope.of(this);
  Duration moving(Duration duration) => motionEnabled ? duration : Duration.zero;
}

class _Landing extends Simulation {
  _Landing(this._spring, double start, this._end) : _down = start > _end;
  final SpringSimulation _spring;
  final double _end;
  final bool _down;

  bool _crossed(double time) => _down ? _spring.x(time) <= _end : _spring.x(time) >= _end;

  @override
  double x(double time) => isDone(time) ? _end : _spring.x(time);

  @override
  double dx(double time) => _spring.dx(time);

  @override
  bool isDone(double time) => time > 0 && (_crossed(time) || _spring.isDone(time));
}

class SpringController extends AnimationController {
  SpringController({required super.vsync, SpringDescription? spring, super.duration, super.reverseDuration, super.value, super.debugLabel}) : _spring = spring ?? Motion.surface;
  final SpringDescription _spring;
  double _carry = 0;

  void carry(double velocity) => _carry = velocity;

  TickerFuture? _go(double target, double? from) {
    final speed = _carry != 0 ? _carry : (from == null ? velocity : 0.0);
    _carry = 0;
    if (from != null) value = from;
    if (!MotionPolicy.enabled || value == target) return null;
    final landing = _Landing(SpringSimulation(_spring, value, target, speed, tolerance: Motion.rest), value, target);
    return target == upperBound ? animateWith(landing) : animateBackWith(landing);
  }

  @override
  TickerFuture forward({double? from}) => _go(upperBound, from) ?? animateTo(upperBound, duration: Duration.zero);

  @override
  TickerFuture reverse({double? from}) => _go(lowerBound, from) ?? animateBack(lowerBound, duration: Duration.zero);
}

const double _underShift = 0.12;
const double _enterShift = 0.05;
const double _backEdge = 24;

class QuietRoute<T> extends PageRoute<T> {
  QuietRoute({required this.builder, super.settings});
  final WidgetBuilder builder;

  @override
  Duration get transitionDuration => MotionPolicy.enabled ? Motion.page : Duration.zero;

  @override
  bool get opaque => true;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  AnimationController createAnimationController() => SpringController(vsync: navigator!, duration: transitionDuration, debugLabel: debugLabel);

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => nextRoute is QuietRoute;

  @override
  DelegatedTransitionBuilder get delegatedTransition => _under;

  static Widget? _under(BuildContext context, Animation<double> animation, Animation<double> secondary, bool allowSnapshotting, Widget? child) => _UnderPage(cover: secondary, child: child);

  @override
  void handleCancelBackGesture() => endBack(leave: false);

  @override
  void handleCommitBackGesture() => endBack(leave: true);

  void endBack({required bool leave, double velocity = 0}) {
    final motion = controller! as SpringController;
    final owner = navigator;
    if (isCurrent) {
      motion.carry(velocity);
      if (leave) {
        owner?.pop();
      } else {
        motion.forward();
      }
    }
    if (!motion.isAnimating) {
      owner?.didStopUserGesture();
      return;
    }
    late final AnimationStatusListener finish;
    finish = (_) {
      owner?.didStopUserGesture();
      motion.removeStatusListener(finish);
    };
    motion.addStatusListener(finish);
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => builder(context);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => _UnderPage(
        cover: secondaryAnimation,
        child: _OverPage(route: this, shown: animation, child: _BackEdge(route: this, child: child)),
      );
}

Route<T> quietRoute<T>(BuildContext context, WidgetBuilder builder) => QuietRoute<T>(builder: builder);

bool _dragging(BuildContext context) => Navigator.maybeOf(context)?.userGestureInProgress ?? false;

class _OverPage extends StatelessWidget {
  const _OverPage({required this.route, required this.shown, required this.child});
  final QuietRoute<dynamic> route;
  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: shown,
        builder: (context, child) {
          final dragged = route.popGestureInProgress;
          return FractionalTranslation(
            translation: Offset((1 - shown.value) * (dragged ? 1 : _enterShift), 0),
            child: Opacity(opacity: dragged ? 1 : (shown.value * 1.4).clamp(0.0, 1.0), child: child),
          );
        },
        child: CustomPaint(foregroundPainter: _EdgeShadow(shown, () => route.popGestureInProgress), child: child),
      );
}

class _UnderPage extends StatelessWidget {
  const _UnderPage({required this.cover, required this.child});
  final Animation<double> cover;
  final Widget? child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: cover,
        builder: (context, child) => FractionalTranslation(translation: Offset(_dragging(context) ? -_underShift * cover.value : 0, 0), child: child),
        child: CustomPaint(foregroundPainter: _Shade(cover, () => context.mounted && _dragging(context)), child: child),
      );
}

class _Shade extends CustomPainter {
  _Shade(this.cover, this.dragged) : super(repaint: cover);
  final Animation<double> cover;
  final bool Function() dragged;

  @override
  void paint(Canvas canvas, Size size) {
    if (cover.value > 0 && dragged()) canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black.withValues(alpha: 0.12 * cover.value));
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_Shade old) => old.cover != cover;
}

class _EdgeShadow extends CustomPainter {
  _EdgeShadow(this.shown, this.dragged) : super(repaint: shown);
  final Animation<double> shown;
  final bool Function() dragged;

  @override
  void paint(Canvas canvas, Size size) {
    if (shown.value >= 1 || shown.value <= 0 || !dragged()) return;
    final rect = Rect.fromLTWH(-10, 0, 10, size.height);
    canvas.drawRect(rect, Paint()..shader = LinearGradient(colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: 0.12)]).createShader(rect));
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_EdgeShadow old) => old.shown != shown;
}

class _BackEdge extends StatefulWidget {
  const _BackEdge({required this.route, required this.child});
  final QuietRoute<dynamic> route;
  final Widget child;

  @override
  State<_BackEdge> createState() => _BackEdgeState();
}

class _BackEdgeState extends State<_BackEdge> with WidgetsBindingObserver {
  bool _dragging = false;

  bool get _ready => MotionPolicy.enabled && widget.route.isCurrent && widget.route.popGestureEnabled;

  double get _width => context.size?.width ?? 360;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_dragging) {
      final owner = widget.route.navigator;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (owner?.mounted ?? false) owner!.didStopUserGesture();
      });
    }
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_ready) return false;
    widget.route.handleStartBackGesture(progress: 1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) => widget.route.handleUpdateBackGestureProgress(progress: 1 - backEvent.progress);

  @override
  void handleCancelBackGesture() => widget.route.handleCancelBackGesture();

  @override
  void handleCommitBackGesture() => widget.route.handleCommitBackGesture();

  void _start(DragStartDetails details) {
    if (_dragging || !_ready) return;
    _dragging = true;
    widget.route.handleStartBackGesture(progress: 1);
  }

  void _update(DragUpdateDetails details) {
    if (!_dragging) return;
    widget.route.handleUpdateBackGestureProgress(progress: (widget.route.animation!.value - details.primaryDelta! / _width).clamp(0.0, 1.0));
  }

  void _finish(double velocity) {
    if (!_dragging) return;
    _dragging = false;
    final speed = velocity / _width;
    final leave = speed.abs() >= 1 ? speed > 0 : widget.route.animation!.value < 2 / 3;
    widget.route.endBack(leave: leave, velocity: -speed);
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _backEdge + MediaQuery.paddingOf(context).left,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              excludeFromSemantics: true,
              onHorizontalDragStart: _start,
              onHorizontalDragUpdate: _update,
              onHorizontalDragEnd: (details) => _finish(details.primaryVelocity ?? 0),
              onHorizontalDragCancel: () => _finish(0),
            ),
          ),
        ],
      );
}

class SpringValue extends StatefulWidget {
  const SpringValue({super.key, required this.target, required this.builder});
  final double target;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<SpringValue> createState() => _SpringValueState();
}

class _SpringValueState extends State<SpringValue> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(vsync: this, value: widget.target);

  @override
  void didUpdateWidget(SpringValue old) {
    super.didUpdateWidget(old);
    if (old.target != widget.target) springTo(_controller, widget.target);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _controller, builder: (context, _) => widget.builder(context, _controller.value));
}

void springTo(AnimationController controller, double target, {double? velocity}) {
  if (!MotionPolicy.enabled) {
    controller.value = target;
    return;
  }
  controller.animateWith(SpringSimulation(Motion.plate, controller.value, target, velocity ?? controller.velocity, tolerance: Motion.rest, snapToEnd: true));
}

class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.open, required this.child});
  final bool open;
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.move, value: widget.open ? 1 : 0)
    ..addStatusListener((status) {
      if (status == AnimationStatus.dismissed) setState(() {});
    });
  late final CurvedAnimation _height = CurvedAnimation(parent: _controller, curve: Motion.enter, reverseCurve: Motion.enter.flipped);

  @override
  void didUpdateWidget(Reveal old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (!MotionPolicy.enabled) {
      _controller.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _height.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.open && _controller.isDismissed) return const SizedBox.shrink();
    return SizeTransition(sizeFactor: _height, alignment: Alignment.topLeft, child: IgnorePointer(ignoring: !widget.open, child: widget.child));
  }
}

class Arrive extends StatefulWidget {
  const Arrive({super.key, required this.child});
  final Widget child;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.fade, value: MotionPolicy.enabled ? 0 : 1);

  @override
  void initState() {
    super.initState();
    if (MotionPolicy.enabled) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _controller, child: widget.child);
}

class Settle extends StatefulWidget {
  const Settle({super.key, required this.ready, required this.child});
  final bool ready;
  final Widget child;

  @override
  State<Settle> createState() => _SettleState();
}

class _SettleState extends State<Settle> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.move, value: 1);
  late final CurvedAnimation _height = CurvedAnimation(parent: _controller, curve: Motion.enter);
  late final CurvedAnimation _opacity = CurvedAnimation(parent: _controller, curve: const Interval(0, 0.6));
  double _from = 0;

  @override
  void didUpdateWidget(Settle old) {
    super.didUpdateWidget(old);
    if (old.ready || !widget.ready || !MotionPolicy.enabled) return;
    final box = context.findRenderObject();
    _from = box is RenderBox && box.hasSize ? box.size.height : 0;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _height.dispose();
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _HeightFrom(from: _from, progress: _height, child: FadeTransition(opacity: _opacity, child: widget.child));
}

class _HeightFrom extends SingleChildRenderObjectWidget {
  const _HeightFrom({required this.from, required this.progress, required super.child});
  final double from;
  final Animation<double> progress;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHeightFrom(from, progress);

  @override
  void updateRenderObject(BuildContext context, _RenderHeightFrom renderObject) => renderObject.from = from;
}

class _RenderHeightFrom extends RenderProxyBox {
  _RenderHeightFrom(this._from, this._progress);
  double _from;
  final Animation<double> _progress;
  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  set from(double value) {
    if (_from == value) return;
    _from = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _progress.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _progress.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    child!.layout(constraints, parentUsesSize: true);
    final full = child!.size;
    size = _progress.value >= 1 ? full : constraints.constrain(Size(full.width, lerpDouble(_from, full.height, _progress.value)!));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.height >= child!.size.height) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(needsCompositing, offset, Offset.zero & size, super.paint, oldLayer: _clip.layer);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

class LiveNumber extends StatelessWidget {
  const LiveNumber({super.key, required this.value, required this.format, required this.style, this.textAlign, this.maxLines, this.overflow});
  final num value;
  final String Function(double value) format;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.toDouble()),
        duration: context.moving(Motion.page),
        curve: Motion.enter,
        builder: (context, shown, _) => Text(format(shown), semanticsLabel: format(value.toDouble()), textAlign: textAlign, maxLines: maxLines, overflow: overflow, style: style),
      );
}

class LiveBar extends StatelessWidget {
  const LiveBar({super.key, required this.value, required this.color, required this.track, this.height = 6});
  final double value;
  final Color color;
  final Color track;
  final double height;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.clamp(0.0, 1.0)),
        duration: context.moving(Motion.page),
        curve: Motion.enter,
        builder: (context, shown, _) => Semantics(
          value: '${(value * 100).round()}%',
          child: CustomPaint(size: Size(double.infinity, height), painter: _BarPainter(shown, color, track)),
        ),
      );
}

class _BarPainter extends CustomPainter {
  const _BarPainter(this.value, this.color, this.track);
  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    canvas.drawRRect(shape, Paint()..color = track);
    if (value <= 0) return;
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * value, size.height), Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value || old.color != color || old.track != track;
}

class CheckDraw extends StatefulWidget {
  const CheckDraw({super.key, required this.done, required this.fill, required this.ink, required this.ring, this.size = 22, this.radius = 7, this.stroke = 1.5});
  final bool done;
  final Color fill;
  final Color ink;
  final Color ring;
  final double size;
  final double radius;
  final double stroke;

  @override
  State<CheckDraw> createState() => _CheckDrawState();
}

class _CheckDrawState extends State<CheckDraw> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.move, reverseDuration: Motion.fade, value: widget.done ? 1 : 0);

  @override
  void didUpdateWidget(CheckDraw old) {
    super.didUpdateWidget(old);
    if (old.done == widget.done) return;
    if (!MotionPolicy.enabled) {
      _controller.value = widget.done ? 1 : 0;
    } else if (widget.done) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.square(widget.size), painter: _CheckPainter(_controller, widget)));
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.progress, this.look) : super(repaint: progress);
  final Animation<double> progress;
  final CheckDraw look;

  @override
  void paint(Canvas canvas, Size size) {
    final box = const Interval(0, 0.5, curve: Curves.easeOut).transform(progress.value);
    final line = const Interval(0.25, 1, curve: Curves.easeOutCubic).transform(progress.value);
    final shape = RRect.fromRectAndRadius((Offset.zero & size).deflate(look.stroke / 2), Radius.circular(look.radius - look.stroke / 2));
    if (box > 0) canvas.drawRRect(shape, Paint()..color = look.fill.withValues(alpha: look.fill.a * box));
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = look.stroke
        ..color = Color.lerp(look.ring, look.fill, box)!,
    );
    if (line <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.29, size.height * 0.51)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.73, size.height * 0.36);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * line),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.085
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = look.ink,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.look.fill != look.fill || old.look.ink != look.ink || old.look.ring != look.ring || old.look.done != look.done;
}

class HitHeight extends StatelessWidget {
  const HitHeight({super.key, required this.child, this.height = 44});
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(constraints: BoxConstraints(minHeight: height), child: Center(widthFactor: 1, heightFactor: 1, child: child));
}
