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
  'send': Hue.blue,
  'phone': Hue.green,
  'mail': Hue.indigo,
  'wallet': Hue.green,
  'bed': Hue.violet,
  'compass': Hue.red,
  'food': Hue.amber,
  'walk': Hue.green,
  'baby': Hue.pink,
  'fire': Hue.red,
  'health': Hue.red,
  'heart': Hue.pink,
  'rings': Hue.amber,
  'access': Hue.blue,
  'shield': Hue.green,
  'drop': Hue.red,
  'coins': Hue.amber,
  'medal': Hue.amber,
  'sport': Hue.indigo,
  'work': Hue.indigo,
  'music': Hue.violet,
  'mind': Hue.violet,
  'camera': Hue.teal,
  'user': Hue.blue,
  'academic': Hue.teal,
};

(Color, Color) iconPair(Pal c, String icon) {
  final tone = c.iconTone;
  if (tone != null) return (tone, Color.alphaBlend(tone.withValues(alpha: c.dark ? 0.16 : 0.1), c.surface));
  final hue = _hues[icon];
  return hue == null ? (c.text, c.background) : c.hue(hue);
}

class IconPad extends StatelessWidget {
  const IconPad(this.icon, {super.key, this.size = 36, this.iconSize = 20, this.radius = 10, this.colors});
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
      decoration: BoxDecoration(
        borderRadius: rounded(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.alphaBlend(color.withValues(alpha: 0.02), pad), Color.alphaBlend(color.withValues(alpha: 0.09), pad)]),
      ),
      alignment: Alignment.center,
      child: AppIcon(icon, size: iconSize, color: color),
    );
  }
}
