import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import 'appearance.dart';
import 'derived.dart';
import 'icons.dart';
import 'motion.dart';
import 'pal_fade.dart';
import 'schedule_screen.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

const double _tileWidth = 64;
const double _tileGap = 12;
const double _tileHeight = 88;
const double _tileLift = 8;
const double _previewBarReserve = 86;
const double _previewWidth = 360;
const double _previewHeight = 620;

class ThemePage extends StatefulWidget {
  const ThemePage({super.key});

  @override
  State<ThemePage> createState() => _ThemePageState();
}

class _ThemePageState extends State<ThemePage> {
  PageController? _main;
  int _index = 0;
  int _applied = 0;
  int _pointers = 0;
  bool _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_main != null) return;
    final platformDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final found = lookPresets.indexWhere((p) => p.matches(context.app.store.prefs.value, platformDark: platformDark));
    _index = found >= 0 ? found : (context.pal.dark ? 1 : 0);
    _applied = _index;
    _main = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _main?.dispose();
    super.dispose();
  }

  void _onPage(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    HapticFeedback.selectionClick();
  }

  void _settle() {
    if (_pointers > 0 || _active || _index == _applied) return;
    _applied = _index;
    context.app.store.setPrefs(lookPresets[_index].applyTo);
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) _active = true;
    if (notification is ScrollEndNotification) {
      _active = false;
      _settle();
    }
    return false;
  }

  void _dragTiles(DragUpdateDetails details) {
    final main = _main!;
    if (!main.hasClients || !main.position.haveDimensions) return;
    main.position.jumpTo((main.position.pixels - details.delta.dx * main.position.viewportDimension / (_tileWidth + _tileGap)).clamp(0.0, main.position.viewportDimension * (lookPresets.length - 1)));
  }

  void _endTiles(DragEndDetails details) {
    final main = _main!;
    if (!main.hasClients || !main.position.haveDimensions) return;
    final velocity = details.primaryVelocity ?? 0;
    final page = main.page!;
    final target = (velocity.abs() > 400 ? page - velocity.sign * 0.5 : page).round().clamp(0, lookPresets.length - 1);
    unawaited(main.animateToPage(target, duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic));
  }

  void _toggleMode() {
    final dark = context.pal.dark;
    if (lookPresets[_index].isBase) {
      unawaited(_jump(dark ? 0 : 1));
    } else {
      context.app.store.setPrefs((p) => p.copyWith(theme: dark ? ThemeChoice.light : ThemeChoice.dark));
    }
  }

  Future<void> _jump(int index) async {
    final main = _main!;
    if (index == _index) return;
    if (context.motionEnabled) {
      final steps = (index - _index).abs();
      await main.animateToPage(index, duration: Duration(milliseconds: (200 + 40 * steps).clamp(200, 360)), curve: Curves.easeOutCubic);
    } else {
      main.jumpToPage(index);
    }
    if (!mounted) return;
    setState(() => _index = index);
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _settle() : null);
  }

  @override
  Widget build(BuildContext context) {
    final main = _main!;
    return PalFade(
      child: Builder(
        builder: (context) {
          final c = context.pal;
          return Scaffold(
            backgroundColor: c.pageGray,
            body: SafeArea(
              child: Listener(
                onPointerDown: (_) => _pointers++,
                onPointerUp: (_) {
                  _pointers = (_pointers - 1).clamp(0, 10);
                  if (_pointers == 0) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _settle() : null);
                },
                onPointerCancel: (_) => _pointers = (_pointers - 1).clamp(0, 10),
                child: Column(
                  children: [
                    BackBar(
                      title: 'Тема приложения',
                      actions: [
                        Tap(
                          label: c.dark ? 'Светлый режим' : 'Тёмный режим',
                          onTap: _toggleMode,
                          child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon(c.dark ? 'sun' : 'moon', size: 22, color: c.text))),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(groupedSide, 4, groupedSide, 0),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final height = (box.maxWidth / _previewWidth * _previewHeight).clamp(0.0, box.maxHeight);
                            return Align(
                              alignment: Alignment.topCenter,
                              child: SizedBox(
                                height: height,
                                child: DecoratedBox(
                                  position: DecorationPosition.foreground,
                                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), border: Border.all(color: c.link.withValues(alpha: 0.6), width: 1.5)),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(30),
                                    child: NotificationListener<ScrollNotification>(
                                      onNotification: _onScroll,
                                      child: Derived<Prefs>(
                                        listenable: context.app.store.prefs,
                                        read: () => context.app.store.prefs.value,
                                        builder: (context, prefs) => PageView.builder(
                                          controller: main,
                                          physics: const _SnapPhysics(),
                                          onPageChanged: _onPage,
                                          itemCount: lookPresets.length,
                                          itemBuilder: (context, i) => _PageFrame(
                                            controller: main,
                                            index: i,
                                            initial: _index,
                                            background: c.pageGray,
                                            child: ThemePreview(pal: _previewPal(lookPresets[i], prefs, c), live: prefs.activeTeacher.isNotEmpty || context.app.store.selection.value.group.isNotEmpty),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: _tileHeight + _tileLift,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragUpdate: _dragTiles,
                        onHorizontalDragEnd: _endTiles,
                        child: _TileStrip(controller: main, initial: _index, selected: _index, onTap: _jump),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _TitleFade(controller: main, initial: _index, color: c.text),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

}

Pal _previewPal(LookPreset preset, Prefs prefs, Pal current) {
  final dark = preset.dark ?? current.dark;
  final base = dark ? Pal.darkPal : Pal.light;
  return resolvePal(base, preset.applyTo(prefs).copyWith(theme: dark ? ThemeChoice.dark : ThemeChoice.light), season: current.season);
}

class _SnapPhysics extends PageScrollPhysics {
  const _SnapPhysics({super.parent});

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) => _SnapPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.4, stiffness: 900, ratio: 1.1);

  @override
  double get minFlingVelocity => 200;
}

double _pageOf(PageController controller, int fallback) =>
    controller.hasClients && controller.position.haveDimensions ? controller.page! : fallback.toDouble();

class _PageFrame extends StatelessWidget {
  const _PageFrame({required this.controller, required this.index, required this.initial, required this.background, required this.child});
  final PageController controller;
  final int index;
  final int initial;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: background,
      child: AnimatedBuilder(
        animation: controller,
        child: ClipRRect(borderRadius: BorderRadius.circular(30), child: child),
        builder: (context, child) {
          final distance = (index - _pageOf(controller, initial)).abs().clamp(0.0, 1.0);
          final eased = Curves.easeOut.transform(distance);
          return Opacity(
            opacity: 1 - 0.3 * eased,
            child: Transform.scale(scale: 1 - 0.04 * eased, child: child),
          );
        },
      ),
    );
  }
}

class _TitleFade extends StatelessWidget {
  const _TitleFade({required this.controller, required this.initial, required this.color});
  final PageController controller;
  final int initial;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final page = _pageOf(controller, initial);
        final nearest = page.round().clamp(0, lookPresets.length - 1);
        final away = (page - nearest).abs() * 2;
        return Opacity(
          opacity: (1 - away).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset((page - nearest) * 40, 0),
            child: Text(lookPresets[nearest].name, style: T.subject.copyWith(color: color)),
          ),
        );
      },
    );
  }
}

class _TileStrip extends StatelessWidget {
  const _TileStrip({required this.controller, required this.initial, required this.selected, required this.onTap});
  final PageController controller;
  final int initial;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final page = controller.hasClients && controller.position.haveDimensions ? controller.page! : initial.toDouble();
          const slot = _tileWidth + _tileGap;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (var i = 0; i < lookPresets.length; i++)
                Positioned(
                  left: box.maxWidth / 2 + (i - page) * slot - _tileWidth / 2,
                  top: _tileLift,
                  width: _tileWidth,
                  height: _tileHeight,
                  child: _LookTile(preset: lookPresets[i], closeness: Curves.easeOut.transform((1 - (i - page).abs()).clamp(0.0, 1.0)), onTap: () => onTap(i)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LookTile extends StatelessWidget {
  const _LookTile({required this.preset, required this.closeness, required this.onTap});
  final LookPreset preset;
  final double closeness;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final base = preset.isBase;
    return Tap(
      label: 'Тема ${preset.name}',
      onTap: onTap,
      child: Transform.translate(
        offset: Offset(0, -6 * closeness),
        child: Transform.scale(
          scale: 0.86 + 0.14 * closeness,
          child: Container(
          width: _tileWidth,
          height: _tileHeight,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Color.lerp(Colors.transparent, c.link, closeness)!, width: 2.5)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              color: base ? preset.second : null,
              gradient: base ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [preset.first, preset.second]),
              border: Border.all(color: c.hairline),
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Container(
                  height: 22,
                  decoration: BoxDecoration(color: base ? preset.first : Colors.white.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

class ThemePreview extends StatelessWidget {
  const ThemePreview({super.key, required this.pal, this.live = false});
  final Pal pal;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return PalScope(
      pal: pal,
      child: live ? _LiveScreen(pal: pal) : _MockScreen(pal: pal),
    );
  }
}

class _LiveScreen extends StatefulWidget {
  const _LiveScreen({required this.pal});
  final Pal pal;

  @override
  State<_LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<_LiveScreen> {
  final ValueNotifier<int> _tab = ValueNotifier(1);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    final mq = MediaQuery.of(context);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / _previewWidth;
          final height = box.maxHeight / scale;
          final padding = EdgeInsets.only(top: 30, bottom: pal.glass ? _previewBarReserve : 0);
          final schedule = MediaQuery(
            data: mq.copyWith(size: Size(_previewWidth, height), padding: padding, viewPadding: padding),
            child: ScheduleScreen(controller: context.app),
          );
          return FittedBox(
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: _previewWidth,
              height: height,
              child: ColoredBox(
                color: pal.background,
                child: pal.glass
                    ? Stack(children: [
                        Positioned.fill(child: schedule),
                        Positioned(left: 16, right: 16, bottom: 10, child: AppBottomBar(tab: _tab)),
                      ])
                    : Column(children: [Expanded(child: schedule), AppBottomBar(tab: _tab)]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MockScreen extends StatelessWidget {
  const _MockScreen({required this.pal});
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: pal.background,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('6 ноября', style: T.title.copyWith(color: pal.text)),
            Text('Четверг · верхняя неделя', style: T.caption.copyWith(color: pal.muted)),
            const SizedBox(height: 16),
            _MockDays(pal: pal),
            const SizedBox(height: 16),
            _MockLesson(pal: pal, time: '08:30', subject: 'Высшая математика', kind: 'lecture', label: 'Лекция', room: 'ауд. 3.101', live: true),
            const SizedBox(height: 8),
            _MockLesson(pal: pal, time: '10:10', subject: 'Программирование', kind: 'lab', label: 'Лабораторная', room: 'ауд. 5.214'),
            const SizedBox(height: 8),
            _MockLesson(pal: pal, time: '11:50', subject: 'Физика', kind: 'practice', label: 'Практика', room: 'ауд. 2.040'),
          ],
        ),
      ),
    );
  }
}

class _MockDays extends StatelessWidget {
  const _MockDays({required this.pal});
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб'];
    return Row(
      children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: i == 3 ? pal.dayOn : Colors.transparent, borderRadius: BorderRadius.circular(pal.glass ? 16 : 8)),
              child: Column(children: [
                Text(names[i], style: T.dayName.copyWith(color: i == 3 ? pal.dayOnText : pal.muted)),
                Text('${3 + i}', style: (i == 3 ? T.dayNumSel : T.dayNum).copyWith(color: i == 3 ? pal.dayOnText : pal.text)),
              ]),
            ),
          ),
      ],
    );
  }
}

class _MockLesson extends StatelessWidget {
  const _MockLesson({required this.pal, required this.time, required this.subject, required this.kind, required this.label, required this.room, this.live = false});
  final Pal pal;
  final String time;
  final String subject;
  final String kind;
  final String label;
  final String room;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final tone = pal.kindTone(kind);
    final accent = tone?.$1 ?? pal.link;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: surfaceDecoration(pal, 16),
      child: Row(
        children: [
          Container(width: 4, height: 44, decoration: BoxDecoration(color: live ? pal.link : accent, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(time, style: T.micro.copyWith(color: pal.muted)),
                Text(subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.subject.copyWith(color: pal.text)),
                const SizedBox(height: 4),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: tone?.$2 ?? pal.tint, borderRadius: BorderRadius.circular(8)),
                    child: Text(label, style: T.micro.copyWith(color: accent)),
                  ),
                  const SizedBox(width: 8),
                  Text(room, style: T.micro.copyWith(color: pal.muted)),
                ]),
              ],
            ),
          ),
          AppIcon('chevron', size: 18, color: pal.muted),
        ],
      ),
    );
  }
}
