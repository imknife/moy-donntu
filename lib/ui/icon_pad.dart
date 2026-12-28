import 'package:flutter/material.dart';

import 'icons.dart';
import 'theme.dart';

const _hues = <String, Hue>{
  'gradebook': Hue.green,
  'card': Hue.blue,
  'knowledge': Hue.violet,
  'session': Hue.red,
  'exam': Hue.red,
  'deadline': Hue.amber,
  'note': Hue.teal,
  'chart': Hue.indigo,
  'result': Hue.amber,
  'check': Hue.green,
  'lecture': Hue.blue,
  'plus': Hue.pink,
  'room': Hue.teal,
  'teacher': Hue.violet,
  'campus': Hue.green,
  'people': Hue.blue,
  'checklist': Hue.amber,
  'swap': Hue.indigo,
  'link': Hue.blue,
  'schedule': Hue.blue,
  'share': Hue.teal,
  'bell': Hue.red,
  'star': Hue.amber,
  'appearance': Hue.pink,
  'settings': Hue.indigo,
  'privacy': Hue.green,
  'info': Hue.blue,
  'logout': Hue.red,
  'sync': Hue.green,
  'materials': Hue.amber,
  'file': Hue.indigo,
  'sun': Hue.amber,
  'search': Hue.blue,
};

(Color, Color) iconPair(Pal c, String icon) {
  final tone = c.iconTone;
  if (tone != null) return (tone, Color.alphaBlend(tone.withValues(alpha: 0.12), c.surface));
  final hue = _hues[icon];
  return hue == null ? (c.text, c.background) : c.hue(hue);
}

class IconPad extends StatelessWidget {
  const IconPad(this.icon, {super.key, this.size = 32, this.iconSize = 18, this.radius = 10, this.colors});
  final String icon;
  final double size;
  final double iconSize;
  final double radius;
  final (Color, Color)? colors;

  @override
  Widget build(BuildContext context) {
    final (color, pad) = colors ?? iconPair(context.pal, icon);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: pad, borderRadius: rounded(radius)),
      alignment: Alignment.center,
      child: AppIcon(icon, size: iconSize, color: color),
    );
  }
}
