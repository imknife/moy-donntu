import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import 'derived.dart';
import 'icons.dart';
import 'motion.dart';
import 'overview.dart';
import 'profile.dart';
import 'schedule_screen.dart';
import 'services.dart';
import 'theme.dart';

const _tabIcons = ['home', 'schedule', 'services', 'profile'];
const _tabLabels = ['Обзор', 'Расписание', 'Сервисы', 'Профиль'];
const _tabOrder = [0, 1, 2, 3];

const double _barGap = 10;
const double _barRadius = 33;

double _barHeight(BuildContext context) => 52 + (MediaQuery.textScalerOf(context).scale(T.dayName.fontSize!) * 14 / 11).ceilToDouble();

int tabForStart(String start) => switch (start) {
      'overview' => 0,
      'services' || 'search' => 2,
      'profile' => 3,
      _ => 1,
    };

class Shell extends StatelessWidget {
  const Shell({super.key, required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final pages = Derived<int>(
      listenable: controller.tab,
      read: () => controller.tab.value,
      builder: (context, tab) => IndexedStack(
        index: tab,
        children: [
          const OverviewTab(),
          ScheduleScreen(controller: controller),
          const ServicesTab(),
          const ProfileTab(),
        ],
      ),
    );
    final mq = MediaQuery.of(context);
    final reserve = _barHeight(context) + _barGap * 2;
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: mq.copyWith(padding: mq.padding.copyWith(bottom: mq.padding.bottom + reserve)),
              child: _TabTransition(tab: controller.tab, child: pages),
            ),
          ),
          Positioned(left: 16, right: 16, bottom: _barGap + mq.padding.bottom, child: AppBottomBar(tab: controller.tab)),
        ],
      ),
    );
  }
}

class _TabTransition extends StatefulWidget {
  const _TabTransition({required this.tab, required this.child});
  final ValueNotifier<int> tab;
  final Widget child;

  @override
  State<_TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<_TabTransition> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: 1);
  int _last = 0;

  @override
  void initState() {
    super.initState();
    _last = widget.tab.value;
    widget.tab.addListener(_changed);
  }

  @override
  void dispose() {
    widget.tab.removeListener(_changed);
    _controller.dispose();
    super.dispose();
  }

  void _changed() {
    final next = widget.tab.value;
    if (next == _last) return;
    _last = next;
    if (context.motionEnabled) _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = const Interval(0.15, 1, curve: Curves.easeOut).transform(_controller.value);
        return Opacity(opacity: 0.35 + 0.65 * t, child: child);
      },
    );
  }
}

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.tab});
  final ValueNotifier<int> tab;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final duration = context.motionEnabled ? const Duration(milliseconds: 220) : Duration.zero;
    final slide = Curves.easeOutCubic;
    final plate = c.glass ? (c.dark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.9)) : c.soft;
    final bar = Derived<int>(
      listenable: tab,
      read: () => tab.value,
      builder: (context, current) => Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: duration,
              curve: slide,
              alignment: Alignment(-1 + 2 * current / (_tabOrder.length - 1), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / _tabOrder.length,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: DecoratedBox(decoration: BoxDecoration(color: plate, borderRadius: BorderRadius.circular(_barRadius - 6))),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final i in _tabOrder)
                Expanded(
                  child: Tap(
                    label: _tabLabels[i],
                    onTap: () => tab.value = i,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 30,
                            child: Center(
                              child: AnimatedScale(
                                duration: duration,
                                curve: Curves.easeOutBack,
                                scale: i == current ? 1.06 : 1,
                                child: TweenAnimationBuilder<Color?>(
                                  duration: duration,
                                  tween: ColorTween(end: i == current ? c.link : c.muted),
                                  builder: (context, color, _) => AppIcon(_tabIcons[i], size: 22, color: color ?? c.muted),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          ExcludeSemantics(
                            child: AnimatedDefaultTextStyle(
                              duration: duration,
                              style: T.dayName.copyWith(fontWeight: i == current ? FontWeight.w600 : FontWeight.w500, height: 14 / 11, color: i == current ? c.link : c.muted),
                              child: Text(_tabLabels[i], maxLines: 1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
    final radius = BorderRadius.circular(_barRadius);
    if (!c.glass) {
      return Container(
        height: _barHeight(context),
        decoration: BoxDecoration(color: c.surface, borderRadius: radius),
        foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: c.hairline)),
        child: bar,
      );
    }
    return Container(
      height: _barHeight(context),
      decoration: BoxDecoration(borderRadius: radius, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.dark ? 0.4 : 0.12), blurRadius: 24, offset: const Offset(0, 8))]),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: CustomPaint(
            foregroundPainter: _RimPainter(radius: _barRadius, dark: c.dark),
            child: ColoredBox(color: c.surface.withValues(alpha: c.dark ? 0.78 : 0.72), child: bar),
          ),
        ),
      ),
    );
  }
}

class _RimPainter extends CustomPainter {
  const _RimPainter({required this.radius, required this.dark});
  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.75);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withValues(alpha: dark ? 0.5 : 1), Colors.white.withValues(alpha: dark ? 0.06 : 0.25), Colors.white.withValues(alpha: dark ? 0.16 : 0.6)],
        stops: const [0, 0.55, 1],
      ).createShader(Offset.zero & size);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), paint);
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.radius != radius || old.dark != dark;
}
