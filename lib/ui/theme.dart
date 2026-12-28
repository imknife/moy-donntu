import 'package:flutter/material.dart';

import '../domain/season.dart';
import 'type_settings.dart';

class Pal {
  const Pal({
    required this.dark,
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.link,
    required this.tint,
    required this.border,
    required this.axis,
    required this.soft,
    required this.segmentPill,
    required this.segmentOn,
    required this.segmentOnText,
    required this.danger,
    required this.changes,
    required this.onLink,
    required this.track,
    required this.hairline,
    required this.barIdle,
    this.switchOff = const Color(0xFF5A6675),
    this.switchThumb = const Color(0xFFD3D9E0),
    this.kindColors = const {},
    this.iconTone,
    this.corner = 1,
    this.daySolid = false,
    this.glass = false,
    this.season = Season.none,
    this.pet = false,
  });
  final Map<String, Color> kindColors;
  final bool glass;
  final Season season;
  final bool pet;
  final double corner;
  final Color? iconTone;
  final bool daySolid;

  Color get dayOn => daySolid ? link : tint;
  Color get dayOnText => daySolid ? onLink : link;

  Pal copyWith({Color? link, Color? tint, Color? onLink, Color? segmentOn, Color? segmentOnText, Map<String, Color>? kindColors, Color? iconTone, double? corner, bool? daySolid, bool? glass, Season? season, bool? pet}) => Pal(
        dark: dark,
        background: background,
        surface: surface,
        text: text,
        muted: muted,
        link: link ?? this.link,
        tint: tint ?? this.tint,
        border: border,
        axis: axis,
        soft: soft,
        segmentPill: segmentPill,
        segmentOn: segmentOn ?? this.segmentOn,
        segmentOnText: segmentOnText ?? this.segmentOnText,
        danger: danger,
        changes: changes,
        onLink: onLink ?? this.onLink,
        track: track,
        hairline: hairline,
        barIdle: barIdle,
        switchOff: switchOff,
        switchThumb: switchThumb,
        kindColors: kindColors ?? this.kindColors,
        iconTone: iconTone ?? this.iconTone,
        corner: corner ?? this.corner,
        daySolid: daySolid ?? this.daySolid,
        glass: glass ?? this.glass,
        season: season ?? this.season,
        pet: pet ?? this.pet,
      );

  @override
  bool operator ==(Object other) =>
      other is Pal &&
      other.dark == dark &&
      other.link == link &&
      other.tint == tint &&
      other.onLink == onLink &&
      other.segmentOn == segmentOn &&
      other.segmentOnText == segmentOnText &&
      other.iconTone == iconTone &&
      other.corner == corner &&
      other.daySolid == daySolid &&
      other.glass == glass &&
      other.season == season &&
      other.pet == pet &&
      other.kindColors.length == kindColors.length &&
      kindColors.entries.every((e) => other.kindColors[e.key] == e.value);

  @override
  int get hashCode => Object.hash(dark, link, tint, onLink, segmentOn, segmentOnText, iconTone, corner, daySolid, glass, season, pet, Object.hashAll(kindColors.values));

  static Pal lerp(Pal a, Pal b, double t) {
    Color mix(Color from, Color to) => Color.lerp(from, to, t)!;
    return Pal(
      dark: b.dark,
      background: mix(a.background, b.background),
      surface: mix(a.surface, b.surface),
      text: mix(a.text, b.text),
      muted: mix(a.muted, b.muted),
      link: mix(a.link, b.link),
      tint: mix(a.tint, b.tint),
      border: mix(a.border, b.border),
      axis: mix(a.axis, b.axis),
      soft: mix(a.soft, b.soft),
      segmentPill: mix(a.segmentPill, b.segmentPill),
      segmentOn: mix(a.segmentOn, b.segmentOn),
      segmentOnText: mix(a.segmentOnText, b.segmentOnText),
      danger: mix(a.danger, b.danger),
      changes: mix(a.changes, b.changes),
      onLink: mix(a.onLink, b.onLink),
      track: mix(a.track, b.track),
      hairline: mix(a.hairline, b.hairline),
      barIdle: mix(a.barIdle, b.barIdle),
      switchOff: mix(a.switchOff, b.switchOff),
      switchThumb: mix(a.switchThumb, b.switchThumb),
      kindColors: b.kindColors,
      iconTone: b.iconTone,
      corner: b.corner,
      daySolid: b.daySolid,
      glass: b.glass,
      season: b.season,
      pet: b.pet,
    );
  }
  final bool dark;
  final Color background, surface, text, muted, link, tint, border, axis, soft, segmentPill, segmentOn, segmentOnText, danger, changes, onLink, track, hairline, barIdle, switchOff, switchThumb;

  static const light = Pal(
    dark: false,
    background: Color(0xFFF2F3F5),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF101418),
    muted: Color(0xFF4B5A63),
    link: Color(0xFF006DB0),
    tint: Color(0xFFE3EFF8),
    border: Color(0xFFE6E7EA),
    axis: Color(0xFF848D94),
    soft: Color(0xFFF2F3F5),
    segmentPill: Color(0xFFFFFFFF),
    segmentOn: Color(0xFF101418),
    segmentOnText: Color(0xFFFFFFFF),
    danger: Color(0xFFBC0031),
    changes: Color(0xFFFCEBEE),
    onLink: Color(0xFFFFFFFF),
    track: Color(0xFFE4E5E8),
    hairline: Color(0xFFE3E3E6),
    barIdle: Color(0xFFC9C9CE),
  );

  static const darkPal = Pal(
    dark: true,
    background: Color(0xFF1F2732),
    surface: Color(0xFF26313F),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFF909AA4),
    link: Color(0xFF7EBBF9),
    tint: Color(0xFF1E3F6A),
    border: Color(0xFF1F2732),
    axis: Color(0xFF8D97A1),
    soft: Color(0xFF2E3540),
    segmentPill: Color(0xFF26313F),
    segmentOn: Color(0xFF1E3F6A),
    segmentOnText: Color(0xFF7EBBF9),
    danger: Color(0xFFF0777D),
    changes: Color(0xFF41202C),
    onLink: Color(0xFF0B1620),
    track: Color(0xFF2E3540),
    hairline: Color(0xFF2E3540),
    barIdle: Color(0xFF4D5764),
  );

  Color get skyTop => switch (season) {
        Season.newYear => dark ? const Color(0xFF27405C) : const Color(0xFFD3E5F4),
        Season.winter => dark ? const Color(0xFF263C50) : const Color(0xFFDCE9F3),
        Season.spring => dark ? const Color(0xFF3A3145) : const Color(0xFFFADFE9),
        Season.none => background,
      };

  Color get flake => switch (season) {
        Season.spring => dark ? const Color(0xFFD98CAB) : const Color(0xFFE88FB0),
        _ => dark ? const Color(0xFFB9D3EA) : const Color(0xFF8FBBDD),
      };

  Color get snow => dark ? const Color(0xFFC5D8E8) : const Color(0xFFFFFFFF);
  Color get snowShade => dark ? const Color(0xFF8FA9BF) : const Color(0xFFB4D0E5);

  (Color, Color) hue(Hue hue) => switch (hue) {
        Hue.blue => dark ? (const Color(0xFF7EBBF9), const Color(0xFF213F5F)) : (const Color(0xFF006DB0), const Color(0xFFE3EFF8)),
        Hue.green => dark ? (const Color(0xFF5FCF9A), const Color(0xFF1C3F33)) : (const Color(0xFF137456), const Color(0xFFE1F3EA)),
        Hue.amber => dark ? (const Color(0xFFF0B54A), const Color(0xFF433524)) : (const Color(0xFF8A5A00), const Color(0xFFFBEFD8)),
        Hue.violet => dark ? (const Color(0xFFB9A5FF), const Color(0xFF353057)) : (const Color(0xFF5B3FC4), const Color(0xFFECE8FD)),
        Hue.red => dark ? (const Color(0xFFFF9196), const Color(0xFF482834)) : (const Color(0xFFBC0031), const Color(0xFFFCE8EC)),
        Hue.teal => dark ? (const Color(0xFF5CCAD3), const Color(0xFF18414A)) : (const Color(0xFF006B75), const Color(0xFFDDF1F3)),
        Hue.pink => dark ? (const Color(0xFFF494C0), const Color(0xFF452C42)) : (const Color(0xFFAB2C6A), const Color(0xFFFBE6F0)),
        Hue.indigo => dark ? (const Color(0xFFA6B4FF), const Color(0xFF2D3763)) : (const Color(0xFF3A4FB0), const Color(0xFFE6EAFA)),
      };

  (Color, Color)? kindTone(String kind) {
    final custom = kindColors[kind];
    if (custom != null) return (custom, Color.alphaBlend(custom.withValues(alpha: dark ? 0.22 : 0.14), surface));
    switch (kind) {
      case 'lecture':
        return dark ? (const Color(0xFF5FCF9A), const Color(0xFF1C3A2E)) : (const Color(0xFF137456), const Color(0xFFE5F3EC));
      case 'practice':
        return dark ? (const Color(0xFFF0B54A), const Color(0xFF3D3020)) : (const Color(0xFF8A5A00), const Color(0xFFFBF0DC));
      case 'lab':
        return dark ? (const Color(0xFFB39CFF), const Color(0xFF2F2A4A)) : (const Color(0xFF5B3FC4), const Color(0xFFEEEAFD));
      case 'exam':
        return (danger, changes);
      case 'credit':
        return (link, tint);
    }
    return null;
  }
}

enum Hue { blue, green, amber, violet, red, teal, pink, indigo }

BoxDecoration surfaceDecoration(Pal c, double radius, [Color? color]) {
  return BoxDecoration(color: color ?? c.surface, borderRadius: BorderRadius.circular(cardRadius(c, radius)));
}

const softCorner = 1.375;

const roundCorner = 2.0;

double cardRadius(Pal c, double radius) => c.corner <= 1 ? radius : (radius * c.corner).clamp(radius, 28.0);

class Corners {
  static double scale = 1;
}

BorderRadius rounded(double radius) {
  if (radius <= 4 || Corners.scale <= 1) return BorderRadius.circular(radius);
  return BorderRadius.circular((radius * Corners.scale).clamp(radius, 40.0));
}

class PalScope extends InheritedWidget {
  const PalScope({super.key, required this.pal, required super.child});
  final Pal pal;

  static Pal of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PalScope>()!.pal;

  @override
  bool updateShouldNotify(PalScope old) => old.pal != pal;
}

extension PalContext on BuildContext {
  Pal get pal => PalScope.of(this);
}

class T {
  static TextStyle get display => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w700, fontSize: 40, height: 44 / 40, fontFeatures: [FontFeature.tabularFigures()]);
  static TextStyle get title => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 30, height: 36 / 30, letterSpacing: -0.45, fontFeatures: [FontFeature.tabularFigures()]);
  static TextStyle get numeral => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w300, fontSize: 64, height: 1, letterSpacing: -2.56, fontFeatures: [FontFeature.tabularFigures()]);
  static TextStyle get sentence => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w300, fontSize: 24, height: 30 / 24);
  static TextStyle get sectionLabel => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 10.5, height: 14 / 10.5, letterSpacing: 0.63);
  static TextStyle get heading => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w600, fontSize: 18, height: 24 / 18);
  static TextStyle get body => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w400, fontSize: 14, height: 20 / 14);
  static TextStyle get caption => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w400, fontSize: 13, height: 18 / 13);
  static TextStyle get captionMedium => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 13, height: 18 / 13);
  static TextStyle get captionSemi => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w600, fontSize: 13, height: 18 / 13);
  static TextStyle get micro => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w400, fontSize: 12, height: 16 / 12);
  static TextStyle get microMedium => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 12, height: 16 / 12);
  static TextStyle get microSemi => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w600, fontSize: 12, height: 16 / 12);
  static TextStyle get overline => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w600, fontSize: 11, height: 14 / 11, letterSpacing: 0.4);
  static TextStyle get subject => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 15, height: 21 / 15);
  static TextStyle get dayNum => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 15, height: 1.3);
  static TextStyle get dayNumSel => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w700, fontSize: 15, height: 1.3);
  static TextStyle get lessonTitle => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w700, fontSize: 26, height: 32 / 26);
  static TextStyle get bodyLink => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w500, fontSize: 15, height: 20 / 15);
  static TextStyle get dayName => TextStyle(fontFamily: TypeSettings.family, fontWeight: FontWeight.w400, fontSize: 11, height: 15 / 11);
}
