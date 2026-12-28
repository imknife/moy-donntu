import 'package:flutter/material.dart';

import 'motion.dart';

class Derived<T> extends StatefulWidget {
  const Derived({super.key, required this.listenable, required this.read, required this.builder});
  final Listenable listenable;
  final T Function() read;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Derived<T>> createState() => _DerivedState<T>();
}

class _DerivedState<T> extends State<Derived<T>> {
  late T _value = widget.read();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChange);
  }

  @override
  void didUpdateWidget(Derived<T> old) {
    super.didUpdateWidget(old);
    if (old.listenable != widget.listenable) {
      old.listenable.removeListener(_onChange);
      widget.listenable.addListener(_onChange);
    }
    _value = widget.read();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final next = widget.read();
    if (next != _value) setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}

class Tap extends StatefulWidget {
  const Tap({super.key, required this.onTap, required this.child, this.label, this.onLongPress});
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final String? label;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> with SingleTickerProviderStateMixin {
  static const _still = AlwaysStoppedAnimation<double>(1);
  static const double _sink = 6;
  AnimationController? _press;
  bool _down = false;
  Animation<double> _fade = _still;
  Animation<double> _scale = _still;

  @override
  void dispose() {
    _press?.dispose();
    super.dispose();
  }

  void _set(bool down, {bool cancel = false}) {
    _down = down;
    if (_press == null) {
      if (!down) return;
      final press = AnimationController(vsync: this, duration: Motion.press, reverseDuration: Motion.release)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && !_down) _press!.reverse();
        });
      final curve = CurvedAnimation(parent: press, curve: Curves.easeOut, reverseCurve: Curves.easeInCubic);
      final side = context.size?.longestSide ?? 160;
      setState(() {
        _press = press;
        _fade = Tween(begin: 1.0, end: 0.7).animate(curve);
        _scale = MotionPolicy.enabled ? Tween(begin: 1.0, end: 1 - (_sink / side).clamp(0.015, 0.06)).animate(curve) : _still;
      });
    }
    final press = _press!;
    if (!MotionPolicy.enabled) {
      press.value = down ? 1 : 0;
    } else if (down) {
      press.forward();
    } else if (cancel || press.value >= 0.6) {
      press.reverse();
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false, cancel: true),
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: FadeTransition(opacity: _fade, child: ScaleTransition(scale: _scale, child: widget.child)),
        ),
      );
}
