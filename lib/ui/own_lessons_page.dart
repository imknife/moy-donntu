import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/planned.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField, toggleExamAlerts;
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

const ownKinds = ['other', 'lecture', 'practice', 'lab', 'consultation', 'credit', 'exam'];

String ownLine(PlannedEvent e) {
  final date = parseYmd(e.date);
  final day = date == null ? e.date : (e.repeat == Repeat.once ? '${dayShort[isoDay(date)]}, ${formatDayDate(date)}' : '${dayShort[isoDay(date)]}, ${repeatLabel[e.repeat]!.toLowerCase()}');
  return '$day · ${shortTime(e.start)}–${shortTime(e.end)}';
}

class OwnLessonsPage extends StatelessWidget {
  const OwnLessonsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder(
      valueListenable: app.store.own,
      builder: (context, own, _) => PageScaffold(
        title: 'Свои занятия',
        actions: [
          Tap(label: 'Добавить занятие', onTap: () => showOwnLessonSheet(context), child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('plus', size: 22, color: context.pal.text)))),
        ],
        children: [
          if (own.isEmpty)
            EmptyBox(icon: 'schedule', title: 'Своих занятий нет', actionLabel: 'Добавить', onAction: () => showOwnLessonSheet(context))
          else
            SettingsGroup(top: 0, children: [for (final e in own) SettingsRow(icon: 'schedule', title: e.subject, detail: ownLine(e), onTap: () => showOwnLessonSheet(context, id: e.id))]),
        ],
      ),
    );
  }
}

Future<void> showOwnLessonSheet(BuildContext context, {String? id, DateTime? date, String? kind, String? subject}) {
  final controller = context.app;
  return showAppSheet<void>(context, title: id != null ? 'Занятие' : (kind == null ? 'Новое занятие' : 'Зачёт или экзамен'), builder: (_) => OwnLessonBody(controller: controller, id: id, date: date, kind: kind, subject: subject));
}

class OwnLessonBody extends StatefulWidget {
  const OwnLessonBody({super.key, required this.controller, this.id, this.date, this.kind, this.subject});
  final AppController controller;
  final String? id;
  final DateTime? date;
  final String? kind;
  final String? subject;

  @override
  State<OwnLessonBody> createState() => _OwnLessonBodyState();
}

class _OwnLessonBodyState extends State<OwnLessonBody> {
  late final PlannedEvent? _existing = widget.controller.store.own.value.where((e) => e.id == widget.id).firstOrNull;
  late final TextEditingController _subject = TextEditingController(text: _existing?.subject ?? widget.subject ?? '');
  late final TextEditingController _room = TextEditingController(text: _existing?.rooms.join(', ') ?? '');
  late final TextEditingController _teacher = TextEditingController(text: _existing?.teachers.join(', ') ?? '');
  late String _kind = _existing?.kind ?? widget.kind ?? 'other';
  late DateTime _date = (_existing == null ? null : parseYmd(_existing.date)) ?? widget.date ?? widget.controller.clock.value.today;
  late String _start = _existing?.start ?? '10:00';
  late String _end = _existing?.end ?? '11:30';
  late Repeat _repeat = _existing?.repeat ?? Repeat.once;

  @override
  void dispose() {
    _subject.dispose();
    _room.dispose();
    _teacher.dispose();
    super.dispose();
  }

  bool get _session => sessionKinds.contains(_kind);

  late final List<String> _subjects = widget.controller.ownSubjects;

  bool get _valid => _subject.text.trim().isNotEmpty && toMinutes(_end) > toMinutes(_start);

  Future<void> _pickDate() async {
    final today = widget.controller.clock.value.today;
    final picked = await showDatePicker(context: context, initialDate: DateTime(_date.year, _date.month, _date.day), firstDate: DateTime(today.year - 1), lastDate: DateTime(today.year + 2, 12, 31));
    if (picked != null && mounted) setState(() => _date = DateTime.utc(picked.year, picked.month, picked.day));
  }

  Future<String?> _pickTime(String current) async {
    final minutes = toMinutes(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    return picked == null ? null : '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickStart() async {
    final next = await _pickTime(_start);
    if (next == null || !mounted) return;
    final length = toMinutes(_end) - toMinutes(_start);
    final end = (toMinutes(next) + (length > 0 ? length : 90)).clamp(0, 24 * 60 - 1);
    setState(() {
      _start = next;
      _end = '${(end ~/ 60).toString().padLeft(2, '0')}:${(end % 60).toString().padLeft(2, '0')}';
    });
  }

  Future<void> _pickEnd() async {
    final next = await _pickTime(_end);
    if (next != null && mounted) setState(() => _end = next);
  }

  void _save() {
    List<String> one(TextEditingController field) => [if (field.text.trim().isNotEmpty) field.text.trim()];
    widget.controller.store.saveOwn(PlannedEvent(
      id: _existing?.id ?? '${DateTime.now().microsecondsSinceEpoch}',
      date: ymd(_date),
      start: _start,
      end: _end,
      kind: _kind,
      subject: _subject.text.trim(),
      rooms: one(_room),
      teachers: one(_teacher),
      repeat: _session ? Repeat.once : _repeat,
    ));
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    if (!await confirm(context, title: 'Удалить занятие?')) return;
    widget.controller.store.removeOwn(_existing!.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetField(controller: _subject, hint: 'Название', onChanged: () => setState(() {})),
      if (_session && _existing == null && _subject.text.trim().isEmpty && _subjects.isNotEmpty) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final s in _subjects) SheetChip(label: s, selected: false, onTap: () => setState(() => _subject.text = s))]),
      ],
      const SheetLabel('Вид'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final k in ownKinds) SheetChip(label: kindLabel[k]!, selected: _kind == k, onTap: () => setState(() => _kind = k))]),
      const SheetLabel('Когда'),
      SheetGroup(children: [
        SheetRow(title: 'Дата', detail: '${dayNames[isoDay(_date)]}, ${formatDayDate(_date)}', onTap: _pickDate),
        SheetRow(title: 'Начало', detail: shortTime(_start), onTap: _pickStart),
        SheetRow(title: 'Конец', detail: shortTime(_end), onTap: _pickEnd),
      ]),
      if (_session && widget.controller.native.available) ...[
        const SizedBox(height: 12),
        SheetGroup(children: [
          ValueListenableBuilder(
            valueListenable: widget.controller.store.prefs,
            builder: (context, prefs, _) => SheetSwitchRow(title: 'Напоминать накануне', detail: 'В 20:00, обо всех зачётах и экзаменах', value: prefs.examAlerts, onChanged: (_) => toggleExamAlerts(context)),
          ),
        ]),
      ],
      if (!_session) const SizedBox(height: 12),
      if (!_session) Wrap(spacing: 8, runSpacing: 8, children: [for (final r in Repeat.values) SheetChip(label: repeatLabel[r]!, selected: _repeat == r, onTap: () => setState(() => _repeat = r))]),
      const SheetLabel('Где и с кем'),
      SheetField(controller: _room, hint: 'Аудитория или место'),
      const SizedBox(height: 8),
      SheetField(controller: _teacher, hint: 'Преподаватель'),
      const SizedBox(height: 20),
      SheetButton(label: 'Сохранить', enabled: _valid, onTap: _save),
      if (_existing != null) Tap(label: 'Удалить занятие', onTap: _delete, child: Container(height: 48, alignment: Alignment.center, child: Text('Удалить занятие'.cased, style: T.captionSemi.copyWith(color: c.danger)))),
    ]);
  }
}
