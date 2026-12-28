import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../domain/schedule.dart';
import '../domain/season.dart';
import 'appearance.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'lesson_card.dart';
import 'motion.dart';
import 'pal_fade.dart';
import 'scope.dart';
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    return PalFade(
      child: GroupedPage(
        title: 'Оформление',
        children: [
          ValueListenableBuilder<Prefs>(
            valueListenable: store.prefs,
            builder: (context, prefs, _) {
              void set(Prefs Function(Prefs p) change) => store.setPrefs(change);
              final pal = context.pal;
              final platformDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SettingsGroup(title: 'Тема', children: [
                  SettingsToggle(
                    title: 'Как тема устройства',
                    detail: 'Такой же режим, как на вашем устройстве.',
                    value: prefs.theme == ThemeChoice.system,
                    onChanged: (on) => set((p) => p.copyWith(theme: on ? ThemeChoice.system : (pal.dark ? ThemeChoice.dark : ThemeChoice.light))),
                  ),
                  SettingsRow(
                    title: 'Тема',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(presetNamed(prefs, platformDark)?.name ?? 'Своя', style: T.caption.copyWith(color: pal.muted)),
                      const SizedBox(width: 6),
                      AppIcon('chevron', size: 18, color: pal.muted),
                    ]),
                    onTap: () => context.open('appearance-theme'),
                  ),
                ]),
                SettingsGroup(top: 16, children: [
                  SettingsRow(
                    icon: 'appearance',
                    title: 'Цвета занятий',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _Dots(colors: [for (final kind in kindKeys.take(4)) pal.kindTone(kind)?.$1 ?? pal.muted]),
                      const SizedBox(width: 8),
                      AppIcon('chevron', size: 18, color: pal.muted),
                    ]),
                    onTap: () => context.open('lesson-colors'),
                  ),
                ]),
                SettingsGroup(title: 'Сезон', top: 16, children: [
                  SettingsToggle(title: 'Сезонное оформление', detail: seasonStatus(context.app.clock.value.today), value: prefs.seasonal, onChanged: (v) => set((p) => p.copyWith(seasonal: v))),
                  if (prefs.seasonal) SettingsToggle(title: 'Питомец', value: prefs.pet, onChanged: (v) => set((p) => p.copyWith(pet: v))),
                ]),
                SettingsGroup(title: 'Текст', top: 16, children: [
                  Padding(padding: const EdgeInsets.all(8), child: SegmentedPill(options: const ['Обычный', 'Крупный'], value: prefs.largeText ? 1 : 0, onChanged: (i) => set((p) => p.copyWith(largeText: i == 1)), height: 36)),
                ]),
                SettingsGroup(top: 16, children: [
                  SettingsRow(
                    icon: 'settings',
                    title: 'Дополнительные настройки',
                    detail: 'Меню, акценты, скругление, иконки',
                    onTap: () => context.open('appearance-more'),
                  ),
                ]),
                SettingsGroup(top: 16, children: [
                  _ResetRow(onReset: () => set((p) => p.copyWith(accent: 0, accent2: 0, twoAccents: true, kindColors: const {}, iconTone: 'neutral', iconColor: 0, roundCorners: false, daySolid: false, glassMenu: true, seasonal: true, pet: true))),
                ]),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class AppearanceMorePage extends StatelessWidget {
  const AppearanceMorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    return PalFade(
      child: GroupedPage(
        title: 'Дополнительные настройки',
        children: [
          ValueListenableBuilder<Prefs>(
            valueListenable: store.prefs,
            builder: (context, prefs, _) {
              void set(Prefs Function(Prefs p) change) => store.setPrefs(change);
              final customIcon = prefs.iconTone == 'custom';
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SettingsGroup(children: [
                  SettingsToggle(title: 'Прозрачное меню', value: prefs.glassMenu, onChanged: (v) => set((p) => p.copyWith(glassMenu: v))),
                ]),
                SettingsGroup(title: 'Акценты', top: 16, children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SegmentedPill(options: const ['Два акцента', 'Один акцент'], value: prefs.twoAccents ? 0 : 1, onChanged: (i) => set((p) => p.copyWith(twoAccents: i == 0)), height: 36),
                  ),
                  _ColorRow(title: 'Основной', detail: 'Ссылки, выбранный день, переключатели', value: prefs.accent, onChanged: (v) => set((p) => p.copyWith(accent: v))),
                  if (prefs.twoAccents) _ColorRow(title: 'Второй', detail: 'Кнопки и выбранные вкладки', value: prefs.accent2, onChanged: (v) => set((p) => p.copyWith(accent2: v))),
                ]),
                SettingsGroup(title: 'Скругление', top: 16, children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SegmentedPill(options: const ['Средние', 'Круглые'], value: prefs.roundCorners ? 1 : 0, onChanged: (i) => set((p) => p.copyWith(roundCorners: i == 1)), height: 36),
                  ),
                ]),
                SettingsGroup(title: 'Выбранный день', top: 16, children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SegmentedPill(options: const ['Мягкий', 'Яркий'], value: prefs.daySolid ? 1 : 0, onChanged: (i) => set((p) => p.copyWith(daySolid: i == 1)), height: 36),
                  ),
                ]),
                SettingsGroup(title: 'Иконки', top: 16, children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SegmentedPill(
                      options: const ['Обычные', 'Акцентные', 'Свой цвет'],
                      value: const ['neutral', 'accent', 'custom'].indexOf(prefs.iconTone),
                      onChanged: (i) => set((p) => p.copyWith(iconTone: const ['neutral', 'accent', 'custom'][i])),
                      height: 36,
                    ),
                  ),
                  if (customIcon) _ColorRow(title: 'Цвет иконок', value: prefs.iconColor, onChanged: (v) => set((p) => p.copyWith(iconColor: v))),
                ]),
              ]);
            },
          ),
        ],
      ),
    );
  }
}

class _ResetRow extends StatefulWidget {
  const _ResetRow({required this.onReset});
  final VoidCallback onReset;

  @override
  State<_ResetRow> createState() => _ResetRowState();
}

class _ResetRowState extends State<_ResetRow> {
  Timer? _timer;
  bool _done = false;
  int _turns = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _press() {
    widget.onReset();
    HapticFeedback.mediumImpact();
    _timer?.cancel();
    setState(() {
      _done = true;
      _turns++;
    });
    _timer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _done = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final motion = context.motionEnabled;
    final swap = motion ? const Duration(milliseconds: 250) : Duration.zero;
    return Tap(
      onTap: _press,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: c.background, borderRadius: rounded(10)),
              alignment: Alignment.center,
              child: AnimatedRotation(
                turns: _turns.toDouble(),
                duration: motion ? const Duration(milliseconds: 600) : Duration.zero,
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(duration: swap, child: AppIcon(_done ? 'check' : 'close', key: ValueKey(_done), size: 18, color: _done ? c.link : c.text)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: swap,
                layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                child: Text(_done ? 'Оформление сброшено' : 'Сбросить оформление', key: ValueKey(_done), style: T.subject.copyWith(color: _done ? c.link : c.text)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class LessonColorsPage extends StatelessWidget {
  const LessonColorsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.app.store;
    return GroupedPage(
      title: 'Цвета занятий',
      children: [
        ValueListenableBuilder<Prefs>(
          valueListenable: store.prefs,
          builder: (context, prefs, _) => SettingsGroup(children: [
            for (final kind in kindKeys)
              _ColorRow(
                title: kindLabel[kind] ?? kind,
                leading: KindChip(kind: kind),
                value: prefs.kindColors[kind] ?? 0,
                onChanged: (v) => store.setPrefs((p) => p.copyWith(kindColors: {for (final e in p.kindColors.entries) if (e.key != kind) e.key: e.value, if (v != 0) kind: v})),
              ),
          ]),
        ),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.colors});
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return SizedBox(
      width: 24.0 + (colors.length - 1) * 14,
      height: 24,
      child: Stack(children: [
        for (var i = 0; i < colors.length; i++)
          Positioned(left: i * 14.0, child: Container(width: 24, height: 24, decoration: BoxDecoration(shape: BoxShape.circle, color: colors[i], border: Border.all(color: c.island, width: 2)))),
      ]),
    );
  }
}

class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.title, required this.value, required this.onChanged, this.detail, this.leading});
  final String title;
  final String? detail;
  final Widget? leading;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final custom = value != 0 && !accentPresets.contains(value);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        leading ?? Text(title, style: T.subject.copyWith(color: c.text)),
        if (detail != null) Text(detail!, style: T.micro.copyWith(color: c.muted)),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _Swatch(label: 'Стандартный', selected: value == 0, onTap: () => onChanged(0), child: AppIcon('close', size: 16, color: c.muted)),
          for (final preset in accentPresets) _Swatch(label: 'Цвет', color: Color(preset), selected: value == preset, onTap: () => onChanged(preset)),
          _Swatch(label: 'Свой цвет', color: custom ? Color(value) : null, selected: custom, rainbow: !custom, onTap: () => _pickCustom(context, title: title, current: value, onPick: onChanged)),
        ]),
      ]),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.label, required this.selected, required this.onTap, this.color, this.child, this.rainbow = false});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final Widget? child;
  final bool rainbow;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final fill = color;
    return Tap(
      label: label,
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill ?? (rainbow ? null : c.soft),
          gradient: rainbow ? const SweepGradient(colors: [Color(0xFFE53935), Color(0xFFF9A825), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFE53935)]) : null,
          border: Border.all(color: selected ? c.text : c.hairline, width: selected ? 2.5 : 1),
        ),
        alignment: Alignment.center,
        child: selected && (fill != null || rainbow) ? AppIcon('check', size: 16, color: fill != null && !rainbow ? onColor(fill) : Colors.white) : child,
      ),
    );
  }
}

Future<void> _pickCustom(BuildContext context, {required String title, required int current, required ValueChanged<int> onPick}) {
  return showAppSheet<void>(
    context,
    title: title,
    builder: (sheet) => _ColorSheet(current: current, onPick: onPick),
  );
}

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.current, required this.onPick});
  final int current;
  final ValueChanged<int> onPick;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late HSVColor hsv = HSVColor.fromColor(widget.current != 0 ? Color(widget.current) : Color(accentPresets.first));
  late final TextEditingController hex = TextEditingController(text: _hexOf(hsv.toColor()));

  static String _hexOf(Color color) => (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  void _pick(int value) {
    widget.onPick(value);
    Navigator.of(context).pop();
  }

  void _move(HSVColor next) {
    setState(() => hsv = next);
    hex.text = _hexOf(next.toColor());
  }

  void _typed(String text) {
    if (text.length != 6) return;
    final parsed = int.tryParse(text, radix: 16);
    if (parsed == null) return;
    setState(() => hsv = HSVColor.fromColor(Color(0xFF000000 | parsed)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Plane(hsv: hsv, onChanged: _move),
        const SizedBox(height: 14),
        _HueBar(hsv: hsv, onChanged: _move),
        const SizedBox(height: 14),
        Row(children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(color: hsv.toColor(), borderRadius: BorderRadius.circular(14), border: Border.all(color: c.hairline))),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: hex,
              onChanged: _typed,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]'))],
              style: T.subject.copyWith(color: c.text),
              decoration: InputDecoration(
                counterText: '',
                prefixText: '#  ',
                prefixStyle: T.subject.copyWith(color: c.muted),
                filled: true,
                fillColor: c.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 16),
      PrimaryButton(label: 'Готово', onTap: () => _pick(hsv.toColor().toARGB32())),
    ]);
  }
}

class _Drag extends StatelessWidget {
  const _Drag({required this.onPoint, required this.child});
  final void Function(Offset local) onPoint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => onPoint(d.localPosition),
      onVerticalDragStart: (d) => onPoint(d.localPosition),
      onVerticalDragUpdate: (d) => onPoint(d.localPosition),
      onHorizontalDragStart: (d) => onPoint(d.localPosition),
      onHorizontalDragUpdate: (d) => onPoint(d.localPosition),
      child: child,
    );
  }
}

class _Plane extends StatelessWidget {
  const _Plane({required this.hsv, required this.onChanged});
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;
  static const double height = 190;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      void point(Offset p) => onChanged(hsv.withSaturation((p.dx / width).clamp(0.0, 1.0)).withValue(1 - (p.dy / height).clamp(0.0, 1.0)));
      return _Drag(
        onPoint: point,
        child: SizedBox(
          height: height,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [Colors.white, HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor()])),
                  child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black]))),
                ),
              ),
            ),
            Positioned(left: hsv.saturation * width - 13, top: (1 - hsv.value) * height - 13, child: _Thumb(color: hsv.toColor())),
          ]),
        ),
      );
    });
  }
}

class _HueBar extends StatelessWidget {
  const _HueBar({required this.hsv, required this.onChanged});
  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      void point(Offset p) => onChanged(hsv.withHue((p.dx / width).clamp(0.0, 1.0) * 359.99));
      return _Drag(
        onPoint: point,
        child: SizedBox(
          height: 28,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor()]),
                ),
              ),
            ),
            Positioned(left: hsv.hue / 359.99 * width - 14, top: 0, child: _Thumb(color: HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(), size: 28)),
          ]),
        ),
      );
    });
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.color, this.size = 26});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4)],
        ),
      ),
    );
  }
}
