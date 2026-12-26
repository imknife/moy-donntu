import 'package:flutter/material.dart';

import 'motion.dart';
import 'theme.dart';

class PalFade extends StatefulWidget {
  const PalFade({super.key, required this.child, this.duration = const Duration(milliseconds: 420)});
  final Widget child;
  final Duration duration;

  @override
  State<PalFade> createState() => _PalFadeState();
}

class _PalFadeState extends State<PalFade> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration)..addListener(_tick);
  Pal? _from;
  Pal? _to;
  Pal? _shown;

  void _tick() {
    final from = _from;
    final to = _to;
    if (from == null || to == null) return;
    setState(() => _shown = Pal.lerp(from, to, Curves.easeInOut.transform(_controller.value)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final target = PalScope.of(context);
    if (_to == null) {
      _to = target;
      _shown = target;
      return;
    }
    if (target == _to) return;
    if (!MotionPolicy.enabled) {
      _to = target;
      _shown = target;
      return;
    }
    _from = _shown;
    _to = target;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PalScope(pal: _shown ?? PalScope.of(context), child: widget.child);
}
