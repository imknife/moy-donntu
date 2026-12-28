import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/journal.dart';
import '../domain/ticket_import.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'widgets.dart';

String studentsLabel(int n) => '$n ${plural(n, 'студент', 'студента', 'студентов')}';

class RosterPage extends StatelessWidget {
  const RosterPage({super.key, required this.group});
  final String group;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ValueListenableBuilder<Journal>(
      valueListenable: app.store.journal,
      builder: (context, journal, _) {
        final roster = journal.roster(group);
        return PageScaffold(
          title: 'Студенты $group',
          actions: [
            if (roster.isNotEmpty) Tap(label: 'Добавить студентов', onTap: () => showRosterImport(context, group), child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('plus', size: 22, color: context.pal.text)))),
          ],
          children: [
            if (roster.isEmpty)
              EmptyBox(icon: 'people', title: 'Список пуст', actionLabel: 'Добавить студентов', onAction: () => showRosterImport(context, group))
            else ...[
              SettingsGroup(children: [
                for (final (i, s) in roster.indexed)
                  SettingsRow(
                    title: s.name,
                    detail: s.subgroup == 0 ? null : '${s.subgroup} подгруппа',
                    onTap: () => _edit(context, app, s),
                    trailing: Text('${i + 1}', style: T.caption.copyWith(color: context.pal.muted)),
                  ),
              ]),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Отправить список', secondary: true, onTap: () => app.sharing.text(['$group, ${studentsLabel(roster.length)}', for (final (i, s) in roster.indexed) '${i + 1}. ${s.name}'].join('\n'))),
            ],
          ],
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, AppController app, Student student) => showAppSheet<void>(
        context,
        title: 'Студент',
        builder: (_) => _StudentEdit(
          student: student,
          onSave: (next) => app.store.setJournal((j) => j.withRoster(group, sortStudents([for (final s in j.roster(group)) s.id == next.id ? next : s]))),
          onDelete: () => app.store.setJournal((j) => j.withRoster(group, [for (final s in j.roster(group)) if (s.id != student.id) s])),
        ),
      );
}

class _StudentEdit extends StatefulWidget {
  const _StudentEdit({required this.student, required this.onSave, required this.onDelete});
  final Student student;
  final void Function(Student next) onSave;
  final VoidCallback onDelete;

  @override
  State<_StudentEdit> createState() => _StudentEditState();
}

class _StudentEditState extends State<_StudentEdit> {
  late final _name = TextEditingController(text: widget.student.name);
  late int _subgroup = widget.student.subgroup;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetField(controller: _name, hint: 'Фамилия и имя', onChanged: () => setState(() {})),
        const SizedBox(height: 12),
        SegmentedPill(options: const ['Без подгруппы', '1', '2'], value: _subgroup, height: 38, onChanged: (v) => setState(() => _subgroup = v)),
        const SizedBox(height: 16),
        SheetButton(
          label: 'Сохранить',
          enabled: _name.text.trim().isNotEmpty,
          onTap: () {
            widget.onSave(widget.student.copyWith(name: _name.text.trim(), subgroup: _subgroup));
            Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: 8),
        PrimaryButton(
          label: 'Удалить студента',
          secondary: true,
          onTap: () async {
            final navigator = Navigator.of(context);
            if (!await confirm(context, title: 'Удалить студента?', text: 'Вместе с ним удалятся все его отметки')) return;
            widget.onDelete();
            navigator.pop();
          },
        ),
      ]);
}

Future<void> showRosterImport(BuildContext context, String group) => showAppSheet<void>(context, title: 'Список группы', subtitle: group, builder: (_) => _RosterImport(app: context.app, group: group));

class _RosterImport extends StatefulWidget {
  const _RosterImport({required this.app, required this.group});
  final AppController app;
  final String group;

  @override
  State<_RosterImport> createState() => _RosterImportState();
}

class _RosterImportState extends State<_RosterImport> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await widget.app.files.read();
    if (file == null || !mounted) return;
    setState(() {
      try {
        final names = parseRoster(ticketFileText(file.name, file.bytes));
        _error = names.isEmpty ? 'В файле нет фамилий' : null;
        if (names.isNotEmpty) _text.text = names.join('\n');
      } on TicketFileError catch (e) {
        _error = e.message;
      }
    });
  }

  void _save(List<String> names) {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    var n = 0;
    widget.app.store.setJournal((j) {
      final old = j.roster(widget.group);
      return j.withRoster(widget.group, mergeRoster(old, {...old.map((s) => s.name), ...names}.toList(), () => 's$stamp-${n++}'));
    });
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final names = parseRoster(_text.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetField(
        controller: _text,
        hint: 'Каждый студент с новой строки',
        lines: 10,
        autofocus: true,
        onChanged: () => setState(() => _error = null),
      ),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 10, left: 4), child: Text(_error!, style: T.caption.copyWith(color: context.pal.danger))),
      const SizedBox(height: 16),
      SheetButton(label: names.isEmpty ? 'Добавить' : 'Добавить ${studentsLabel(names.length)}', enabled: names.isNotEmpty, onTap: () => _save(names)),
      const SizedBox(height: 8),
      PrimaryButton(label: 'Из файла Word или CSV', secondary: true, onTap: _pick),
    ]);
  }
}
