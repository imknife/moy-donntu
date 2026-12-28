import 'package:flutter/material.dart';

import '../data/store.dart';
import '../domain/season.dart';
import 'theme.dart';

const accentPresets = <int>[
  0xFF1E88E5,
  0xFF00897B,
  0xFFF57C00,
  0xFFE53935,
  0xFFD81B60,
  0xFF7E57C2,
];

class LookPreset {
  const LookPreset(this.name, this.dark, this.accent, this.accent2, this.first, this.second);
  final String name;
  final bool? dark;
  final int accent;
  final int accent2;
  final Color first;
  final Color second;

  bool get isBase => accent == 0;

  bool matches(Prefs prefs, {required bool platformDark}) {
    if (!isBase) return prefs.accent == accent && prefs.accent2 == accent2 && prefs.twoAccents;
    if (prefs.accent != 0) return false;
    final effective = switch (prefs.theme) {
      ThemeChoice.dark => true,
      ThemeChoice.light => false,
      ThemeChoice.system => platformDark,
    };
    return effective == dark;
  }

  Prefs applyTo(Prefs prefs) => isBase
      ? prefs.copyWith(theme: dark! ? ThemeChoice.dark : ThemeChoice.light, accent: 0, accent2: 0, twoAccents: true)
      : prefs.copyWith(accent: accent, accent2: accent2, twoAccents: true);
}

const lookPresets = <LookPreset>[
  LookPreset('Светлая', false, 0, 0, Color(0xFFFFFFFF), Color(0xFFF2F3F5)),
  LookPreset('Тёмная', true, 0, 0, Color(0xFF26313F), Color(0xFF1F2732)),
  LookPreset('Красная', null, 0xFFFF3B4E, 0xFF8E1B2B, Color(0xFFFF3B4E), Color(0xFF8E1B2B)),
  LookPreset('Розовая', null, 0xFFFF2D78, 0xFF8A1048, Color(0xFFFF2D78), Color(0xFF8A1048)),
  LookPreset('Оранжевая', null, 0xFFFF8A2B, 0xFF7A3A0E, Color(0xFFFF8A2B), Color(0xFF7A3A0E)),
  LookPreset('Зелёная', null, 0xFF2FC47A, 0xFF0E5A38, Color(0xFF2FC47A), Color(0xFF0E5A38)),
  LookPreset('Синяя', null, 0xFF3D6BFF, 0xFF1B2F88, Color(0xFF3D6BFF), Color(0xFF1B2F88)),
  LookPreset('Фиолетовая', null, 0xFF8B5CF6, 0xFF3F2390, Color(0xFF8B5CF6), Color(0xFF3F2390)),
];

LookPreset? presetNamed(Prefs prefs, bool platformDark) {
  for (final preset in lookPresets) {
    if (preset.matches(prefs, platformDark: platformDark)) return preset;
  }
  return null;
}

const kindKeys = ['lecture', 'practice', 'lab', 'consultation', 'coursework', 'credit', 'exam'];

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

Color readableOn(Color color, Color background, {double ratio = 4.5}) {
  final toward = background.computeLuminance() < 0.5 ? Colors.white : Colors.black;
  var result = color;
  for (var i = 0; i < 24 && contrastRatio(result, background) < ratio; i++) {
    result = Color.lerp(result, toward, 0.1)!;
  }
  return result;
}

Color onColor(Color color) {
  return contrastRatio(color, Colors.white) >= contrastRatio(color, Colors.black) ? Colors.white : Colors.black;
}

Pal resolvePal(Pal base, Prefs prefs, {Season season = Season.none}) {
  var pal = base;
  if (prefs.accent != 0) {
    final seed = readableOn(Color(prefs.accent), base.surface);
    final tint = Color.alphaBlend(seed.withValues(alpha: base.dark ? 0.2 : 0.14), base.surface);
    final link = readableOn(seed, tint);
    pal = pal.copyWith(link: link, tint: tint, onLink: onColor(link));
  }
  final second = prefs.twoAccents ? (prefs.accent2 != 0 ? Color(prefs.accent2) : null) : (prefs.accent != 0 ? Color(prefs.accent) : pal.link);
  if (second != null) {
    final readable = readableOn(second, base.surface);
    if (base.dark) {
      final fill = Color.alphaBlend(readable.withValues(alpha: 0.2), base.surface);
      pal = pal.copyWith(segmentOn: fill, segmentOnText: readableOn(readable, fill));
    } else {
      final fill = prefs.twoAccents ? second : pal.link;
      pal = pal.copyWith(segmentOn: fill, segmentOnText: onColor(fill));
    }
  }
  final kinds = {for (final e in prefs.kindColors.entries) e.key: readableOn(Color(e.value), base.surface, ratio: 3)};
  final iconTone = switch (prefs.iconTone) {
    'accent' => pal.link,
    'custom' when prefs.iconColor != 0 => readableOn(Color(prefs.iconColor), base.surface, ratio: 3),
    _ => null,
  };
  return pal.copyWith(
    kindColors: kinds,
    iconTone: iconTone,
    corner: prefs.roundCorners ? roundCorner : softCorner,
    daySolid: prefs.daySolid,
    glass: prefs.glassMenu,
    season: prefs.seasonal ? season : Season.none,
    pet: prefs.seasonal && prefs.pet && season != Season.none,
  );
}
