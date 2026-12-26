import 'dart:convert';

import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../domain/models.dart';
import '../domain/planned.dart';
import '../domain/schedule_share.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'scope.dart';
import 'share_image.dart';
import 'sheet.dart';
import 'theme.dart';

enum ShareFormat { image, calendar, text }

const _formatLabel = {ShareFormat.image: 'Картинка', ShareFormat.calendar: 'Календарь', ShareFormat.text: 'Текст'};

Future<void> showShareSheet(BuildContext context, {required ScheduleModel model, required DateTime day, SharePeriod period = SharePeriod.week, ShareFormat format = ShareFormat.image}) {
  final controller = context.app;
  return showAppSheet<void>(
    context,
    title: 'Поделиться',
    subtitle: model.pkg.code,
    builder: (_) => ShareSheetBody(controller: controller, model: model, day: day, period: period, format: format),
  );
}

(DateTime, DateTime) shareBounds(ScheduleModel model, SharePeriod period, DateTime day, DateTime today) {
  switch (period) {
    case SharePeriod.day:
      return (day, day);
    case SharePeriod.week:
      final monday = startOfIsoWeek(day);
      return (monday, addDays(monday, 6));
    case SharePeriod.session:
      final dates = [for (final e in model.pkg.planned) if (!e.own) e.date]..sort();
      return (parseYmd(dates.first)!, parseYmd(dates.last)!);
    case SharePeriod.semester:
      final ends = [for (final p in model.pkg.calendar?.periods ?? const <Period>[]) if (p.kind == 'exams' && p.to.compareTo(ymd(today)) >= 0) p.to]..sort();
      return (today, ends.isEmpty ? addDays(today, 120) : parseYmd(ends.first)!);
  }
}

class ShareSheetBody extends StatefulWidget {
  const ShareSheetBody({super.key, required this.controller, required this.model, required this.day, required this.period, required this.format});
  final AppController controller;
  final ScheduleModel model;
  final DateTime day;
  final SharePeriod period;
  final ShareFormat format;

  @override
  State<ShareSheetBody> createState() => _ShareSheetBodyState();
}

class _ShareSheetBodyState extends State<ShareSheetBody> {
  late SharePeriod _period = widget.period;
  late ShareFormat _format = widget.format;
  late DateTime _day = widget.day;
  bool _busy = false;

  DateTime get _today => widget.controller.clock.value.today;

  List<SharePeriod> get _periods => [
        SharePeriod.day,
        SharePeriod.week,
        if (widget.model.pkg.planned.any((e) => !e.own)) SharePeriod.session,
        if (_format != ShareFormat.image) SharePeriod.semester,
      ];

  (DateTime, DateTime) get _bounds => shareBounds(widget.model, _period, _day, _today);

  List<ShareDay> get _days {
    final (from, to) = _bounds;
    return shareDays(widget.model.items, from, to, where: _period == SharePeriod.session ? (it) => sessionKinds.contains(it.lesson.kind) : null);
  }

  void _setFormat(ShareFormat format) => setState(() {
        _format = format;
        if (!_periods.contains(_period)) _period = SharePeriod.week;
      });

  Future<void> _share() async {
    setState(() => _busy = true);
    final app = widget.controller;
    final (from, to) = _bounds;
    final code = widget.model.pkg.code, range = shareRange(from, to), days = _days;
    try {
      switch (_format) {
        case ShareFormat.text:
          await app.sharing.text(shareText('$code · $range', days, app.names));
        case ShareFormat.image:
          final pages = await shareImages(title: _period == SharePeriod.session ? '$code · Сессия' : code, range: range, days: days, names: app.names);
          await app.sharing.files([for (final (i, bytes) in pages.indexed) (name: 'raspisanie-${i + 1}.png', mime: 'image/png', bytes: bytes)]);
        case ShareFormat.calendar:
          final text = icsCalendar(name: code, days: days, names: app.names, now: DateTime.now());
          final file = (name: 'raspisanie.ics', mime: 'text/calendar', bytes: utf8.encode(text));
          if (!app.native.available || !await app.native.openCalendarFile(await app.sharing.save(file))) await app.sharing.files([file]);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      showToast(context, 'Не удалось поделиться');
      setState(() => _busy = false);
    }
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(context: context, initialDate: DateTime(_day.year, _day.month, _day.day), firstDate: DateTime(_today.year - 1), lastDate: DateTime(_today.year + 1, 12, 31));
    if (picked != null && mounted) setState(() => _day = DateTime.utc(picked.year, picked.month, picked.day));
  }

  @override
  Widget build(BuildContext context) {
    final count = shareCount(_days);
    final (from, to) = _bounds;
    final dated = _period == SharePeriod.day || _period == SharePeriod.week;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [for (final f in ShareFormat.values) SheetChip(label: _formatLabel[f]!, selected: _format == f, onTap: () => _setFormat(f))]),
      const SheetLabel('Период'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final p in _periods) SheetChip(label: sharePeriodLabel[p]!, selected: _period == p, onTap: () => setState(() => _period = p))]),
      const SizedBox(height: 12),
      SheetGroup(children: [
        SheetRow(
          title: shareRange(from, to),
          detail: count == 0 ? 'Занятий нет' : '$count ${plural(count, 'занятие', 'занятия', 'занятий')}',
          onTap: dated ? _pickDay : () {},
          trailing: dated ? null : const SizedBox.shrink(),
        ),
      ]),
      const SizedBox(height: 20),
      SheetButton(label: _busy ? 'Готовлю…' : (_format == ShareFormat.calendar ? 'Добавить в календарь' : 'Поделиться'), enabled: !_busy && count > 0, onTap: _share),
    ]);
  }
}

class CalendarExportPage extends StatelessWidget {
  const CalendarExportPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final model = app.store.prefs.value.activeTeacher.isNotEmpty ? app.teacherModel.value : app.model.value;
    return PageScaffold(
      title: 'Экспорт расписания',
      children: [
        if (model == null)
          EmptyBox(icon: 'calendarExport', title: 'Группа не выбрана', actionLabel: 'Выбрать группу', onAction: () => context.open('groups'))
        else
          DecoratedBox(
            decoration: BoxDecoration(color: context.pal.background),
            child: ShareSheetBody(controller: app, model: model, day: app.clock.value.today, period: SharePeriod.semester, format: ShareFormat.calendar),
          ),
      ],
    );
  }
}
