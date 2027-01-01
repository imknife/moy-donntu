import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart' show LucideIcons;

import 'lucide.dart';
import 'theme.dart';

const Map<String, IconData> iconRegistry = {
  'home': Lucide.house,
  'schedule': Lucide.calendar,
  'services': Lucide.layoutGrid,
  'profile': Lucide.user,
  'search': Lucide.search,
  'bell': Lucide.bell,
  'lecture': Lucide.bookOpen,
  'practice': Lucide.pencil,
  'lab': Lucide.flaskConical,
  'room': Lucide.doorOpen,
  'pin': Lucide.mapPin,
  'changes': Lucide.arrowUpDown,
  'clock': Lucide.clock,
  'chevron': Lucide.chevronRight,
  'chevronLeft': Lucide.chevronLeft,
  'chevronDown': Lucide.chevronDown,
  'check': Lucide.check,
  'close': Lucide.x,
  'back': Lucide.arrowLeft,
  'coffee': Lucide.coffee,
  'teacher': Lucide.contactRound,
  'note': Lucide.notebookPen,
  'campus': Lucide.map,
  'gradebook': Lucide.bookCheck,
  'exam': Lucide.clipboardCheck,
  'academic': Lucide.calendarRange,
  'session': Lucide.hourglass,
  'walk': Lucide.footprints,
  'settings': Lucide.settings,
  'appearance': Lucide.palette,
  'privacy': Lucide.shieldCheck,
  'start': Lucide.smartphone,
  'knowledge': Lucide.libraryBig,
  'feedback': Lucide.messageSquareWarning,
  'sync': Lucide.refreshCw,
  'star': Lucide.star,
  'plus': Lucide.plus,
  'trash': Lucide.trash2,
  'checklist': Lucide.listChecks,
  'pencil': Lucide.pencil,
  'sun': Lucide.sun,
  'moon': Lucide.moon,
  'system': Lucide.monitor,
  'people': Lucide.users,
  'map': Lucide.map,
  'card': Lucide.idCard,
  'user': Lucide.userRound,
  'logout': Lucide.logOut,
  'file': Lucide.fileText,
  'swap': Lucide.arrowUpDown,
  'route': Lucide.route,
  'fit': Lucide.maximize,
  'minus': Lucide.minus,
  'eye': Lucide.eye,
  'calendarExport': Lucide.calendarPlus,
  'share': Lucide.share2,
  'chart': Lucide.chartColumn,
  'materials': Lucide.folderOpen,
  'link': Lucide.link,
  'font': Lucide.type,
  'info': Lucide.info,
  'filter': LucideIcons.slidersHorizontal,
  'deadline': LucideIcons.alarmClock,
  'grip': LucideIcons.gripVertical,
  'cards': LucideIcons.layers,
  'ticket': LucideIcons.dices,
  'timer': LucideIcons.timer,
  'result': LucideIcons.graduationCap,
  'hide': LucideIcons.eyeOff,
  'feed': LucideIcons.rows3,
  'more': LucideIcons.ellipsis,
  'send': LucideIcons.send,
  'phone': LucideIcons.phone,
  'mail': LucideIcons.mail,
  'copy': LucideIcons.copy,
  'camera': LucideIcons.camera,
  'wallet': LucideIcons.wallet,
  'bed': LucideIcons.bedDouble,
  'compass': LucideIcons.compass,
  'food': LucideIcons.utensils,
  'computer': LucideIcons.monitor,
  'ahead': LucideIcons.arrowUp,
  'left': LucideIcons.cornerUpLeft,
  'right': LucideIcons.cornerUpRight,
  'around': LucideIcons.undo2,
  'inside': LucideIcons.building2,
  'play': LucideIcons.play,
  'stop': LucideIcons.square,
  'toilet': LucideIcons.toilet,
  'sport': LucideIcons.dumbbell,
  'baby': LucideIcons.baby,
  'fire': LucideIcons.flame,
  'health': LucideIcons.heartPulse,
  'heart': LucideIcons.heart,
  'rings': LucideIcons.gem,
  'access': LucideIcons.accessibility,
  'shield': LucideIcons.shield,
  'drop': LucideIcons.droplet,
  'trophy': LucideIcons.trophy,
  'coins': LucideIcons.handCoins,
  'doctor': LucideIcons.stethoscope,
  'flower': LucideIcons.flower2,
  'medal': LucideIcons.medal,
  'work': LucideIcons.briefcase,
  'music': LucideIcons.music,
  'mind': LucideIcons.brain,
};

const IconData _unknown = Lucide.circleHelp;

class AppIcon extends StatelessWidget {
  const AppIcon(this.name, {super.key, this.size = 22, required this.color, this.focused = false});
  final String name;
  final double size;
  final Color color;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final pal = context.dependOnInheritedWidgetOfExactType<PalScope>()?.pal;
    final tone = pal?.iconTone;
    final shown = tone != null && color == pal!.text ? tone : color;
    return Icon(iconRegistry[name] ?? _unknown, size: size, color: shown);
  }
}
