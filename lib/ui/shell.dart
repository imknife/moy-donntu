import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/season.dart';
import 'derived.dart';
import 'icons.dart';
import 'motion.dart';
import 'overview.dart';
import 'pet.dart';
import 'profile.dart';
import 'schedule_screen.dart';
import 'season_sky.dart';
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

class Shell extends StatefulWidget {
  const Shell({super.key, required this.controller});
  final AppController controller;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final GlobalKey _pages = GlobalKey();
  final ValueNotifier<bool> _moving = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    widget.controller.tab.addListener(_rest);
  }

  @override
  void dispose() {
    widget.controller.tab.removeListener(_rest);
    _moving.dispose();
    super.dispose();
  }

  void _rest() => _moving.value = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification) _moving.value = true;
    if (notification is ScrollEndNotification) _moving.value = false;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final c = context.pal;
    final pages = _TabStack(tab: controller.tab, children: [
      const OverviewTab(),
      ScheduleScreen(controller: controller),
      const ServicesTab(),
      const ProfileTab(),
    ]);
    final mq = MediaQuery.of(context);
    final bar = _barHeight(context);
    final reserve = bar + _barGap * 2 + (c.pet ? petRoom : 0);
    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: mq.copyWith(padding: mq.padding.copyWith(bottom: mq.padding.bottom + reserve)),
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: KeyedSubtree(key: _pages, child: pages),
              ),
            ),
          ),
          if (c.pet) Positioned(left: 16, right: 16, height: SeasonPet.height(bar), bottom: _barGap + mq.padding.bottom, child: SeasonPet(app: controller, pages: _pages, moving: _moving)),
          Positioned(left: 16, right: 16, bottom: _barGap + mq.padding.bottom, child: AppBottomBar(tab: controller.tab)),
          if (c.season != Season.none) Positioned(left: 16, right: 16, height: bar, bottom: _barGap + mq.padding.bottom, child: const BarEdge(radius: _barRadius)),
        ],
      ),
    );
  }
}

class _TabStack extends StatefulWidget {
  const _TabStack({required this.tab, required this.children});
  final ValueNotifier<int> tab;
  final List<Widget> children;

  @override
  State<_TabStack> createState() => _TabStackState();
}

class _TabStackState extends State<_TabStack> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.fade, value: 1)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed && _from != _to) setState(() => _from = _to);
    });
  late final Animation<double> _leaving = ReverseAnimation(_controller);
  late int _to = widget.tab.value;
  late int _from = _to;

  @override
  void initState() {
    super.initState();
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
    if (next == _to) return;
    setState(() {
      _from = MotionPolicy.enabled ? _to : next;
      _to = next;
    });
    if (MotionPolicy.enabled) _controller.forward(from: 0);
  }

  Animation<double> _opacity(int i) {
    if (_from == _to || i != (_from > _to ? _from : _to)) return kAlwaysCompleteAnimation;
    return i == _to ? _controller : _leaving;
  }

  @override
  Widget build(BuildContext context) {
    final background = context.pal.background;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final (i, child) in widget.children.indexed)
          Offstage(
            offstage: i != _to && i != _from,
            child: TickerMode(
              enabled: i == _to,
              child: IgnorePointer(
                ignoring: i != _to,
                child: ExcludeSemantics(
                  excluding: i != _to,
                  child: FadeTransition(opacity: _opacity(i), child: RepaintBoundary(child: ColoredBox(color: background, child: child))),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.tab});
  final ValueNotifier<int> tab;

  double _labelScale(BuildContext context, double room) {
    final wanted = MediaQuery.textScalerOf(context).scale(T.dayName.fontSize!) / T.dayName.fontSize!;
    final style = DefaultTextStyle.of(context).style.merge(T.dayName.copyWith(fontWeight: FontWeight.w600));
    var widest = 0.0;
    for (final label in _tabLabels) {
      final painter = TextPainter(text: TextSpan(text: label, style: style), textDirection: TextDirection.ltr, maxLines: 1)..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return wanted * widest > room ? room / widest : wanted;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final duration = context.moving(Motion.fade);
    final plate = FractionallySizedBox(
      widthFactor: 1 / _tabOrder.length,
      heightFactor: 1,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: DecoratedBox(decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(_barRadius - 5))),
      ),
    );
    final bar = Derived<int>(
      listenable: tab,
      read: () => tab.value,
      builder: (context, current) => LayoutBuilder(builder: (context, box) {
        final scale = _labelScale(context, box.maxWidth / _tabOrder.length - 8);
        return Stack(
        children: [
          Positioned.fill(
            child: SpringValue(
              target: current.toDouble(),
              builder: (context, at) => Align(alignment: Alignment(-1 + 2 * at / (_tabOrder.length - 1), 0), child: plate),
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
                              child: TweenAnimationBuilder<Color?>(
                                duration: duration,
                                tween: ColorTween(end: i == current ? c.link : c.muted),
                                builder: (context, color, _) => AppIcon(_tabIcons[i], size: 22, color: color ?? c.muted),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          ExcludeSemantics(
                            child: AnimatedDefaultTextStyle(
                              duration: duration,
                              style: T.dayName.copyWith(fontWeight: i == current ? FontWeight.w600 : FontWeight.w500, height: 14 / 11, color: i == current ? c.link : c.muted),
                              child: Text(_tabLabels[i], maxLines: 1, softWrap: false, textScaler: TextScaler.linear(scale)),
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
      );
      }),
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
