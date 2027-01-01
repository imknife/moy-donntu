import 'package:flutter/material.dart';

import '../domain/holidays.dart';
import '../domain/help_desk.dart';
import '../domain/payments.dart';
import '../domain/time_utils.dart';
import 'flow_page.dart';
import 'icons.dart';
import 'pay_page.dart';
import 'scope.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

Future<void> showDesk(BuildContext context, Desk d) => showAppSheet<void>(
      context,
      title: d.title,
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FlowNote(d.detail),
        if (d.place.isNotEmpty)
          FlowLine(
            icon: 'campus',
            title: d.room.isNotEmpty ? 'Аудитория ${d.room}' : 'Корпус ${d.building}',
            detail: 'Показать на карте',
            onTap: () {
              Navigator.of(ctx).pop();
              context.open('campus', d.room.isNotEmpty ? {'building': d.room} : {'building': d.building});
            },
          ),
        for (final p in d.phones) FlowLine(icon: 'phone', title: p, chevron: false, onTap: () => openLink(ctx, phoneLink(p))),
        if (d.mail.isNotEmpty) FlowLine(icon: 'mail', title: d.mail, chevron: false, onTap: () => openLink(ctx, 'mailto:${d.mail}')),
        if (d.link.isNotEmpty) FlowLine(icon: 'link', title: d.linkTitle, chevron: false, onTap: () => openLink(ctx, d.link)),
      ]),
    );

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) => FlowPage(title: 'Куда обратиться', children: [
        for (final (title, list) in deskSections) ...[
          FlowHead(title),
          FlowTiles([for (final d in list) FlowTile(icon: d.icon, title: d.short, note: d.place.isEmpty ? '' : (d.room.isNotEmpty ? d.room : 'корпус ${d.building}'), onTap: () => showDesk(context, d))]),
        ],
        FlowTiles(columns: 3, [
          FlowTile(icon: 'result', title: 'Деканаты', onTap: () => context.open('admission-contacts')),
          FlowTile(icon: 'knowledge', title: 'Библиотека', onTap: () => context.open('library')),
          FlowTile(icon: 'bed', title: 'Общежития', onTap: () => context.open('dorms')),
        ]),
        FlowLine(icon: 'phone', title: hotline, detail: hotlineNote, chevron: false, onTap: () => openLink(context, phoneLink(hotline))),
      ]);
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: app.clock,
      builder: (context, _) {
        final now = app.clock.value;
        final off = {for (final h in publicHolidays) h.date};
        var cleaning = cleaningDay(now.today.year, now.today.month, DateTime.tuesday);
        if (cleaning.isBefore(now.today)) cleaning = cleaningDay(now.today.year, now.today.month + 1, DateTime.tuesday);
        return FlowPage(title: 'Библиотека', detail: libraryHours(now.today, now.minute, holidays: off), children: [
          _Week(today: now.today, cleaning: cleaning, holidays: off),
          FlowFact('Санитарный день', formatDayDate(cleaning)),
          const FlowRule(),
          FlowTiles(columns: 3, [
            FlowTile(icon: 'search', title: 'Каталог', onTap: () => openLink(context, libraryCatalogue)),
            FlowTile(icon: 'sync', title: 'Продлить', onTap: () => openLink(context, libraryRenew)),
            FlowTile(icon: 'lecture', title: 'Учебники', onTap: () => context.open('books')),
            for (final b in const ['2', '9']) FlowTile(icon: 'campus', title: 'Корпус $b', onTap: () => context.open('campus', {'building': b})),
            FlowTile(icon: 'send', title: 'Telegram', onTap: () => openLink(context, 'https://t.me/BIBLDONNTU')),
          ]),
          for (final (title, phone) in libraryPhones) FlowLine(icon: 'phone', title: phone, detail: title, chevron: false, onTap: () => openLink(context, phoneLink(phone))),
          FlowLine(icon: 'mail', title: libraryMail, chevron: false, onTap: () => openLink(context, 'mailto:$libraryMail')),
          FlowLine(icon: 'checklist', title: 'Обходной лист', detail: 'Корпус 2, техническая литература', chevron: false, onTap: () => openLink(context, libraryUrl)),
        ]);
      },
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.today, required this.cleaning, required this.holidays});
  final DateTime today;
  final DateTime cleaning;
  final Set<String> holidays;

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    final monday = DateTime.utc(today.year, today.month, today.day - today.weekday + 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(child: _day(c, monday.add(Duration(days: i)))),
        ],
      ]),
    );
  }

  Widget _day(Pal c, DateTime day) {
    final close = holidays.contains(ymd(day)) || day == cleaning ? 0 : libraryClose(day.weekday);
    final now = day.day == today.day;
    final name = const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][day.weekday - 1];
    return Semantics(
      label: '$name, ${close == 0 ? 'закрыта' : 'с 8 до $close'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: close == 0 ? c.background : c.tint, borderRadius: rounded(14), border: Border.all(color: now ? c.link : Colors.transparent, width: 2)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(children: [
            Text(name.cased, style: T.captionSemi.copyWith(color: c.muted)),
            const SizedBox(height: 4),
            close == 0 ? SizedBox(height: 24, child: AppIcon('minus', size: 16, color: c.muted)) : SizedBox(height: 24, child: Text('8–$close', style: T.subject.copyWith(color: c.link, fontWeight: FontWeight.w700))),
          ]),
        ),
      ),
    );
  }
}
