import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../domain/journal.dart';
import '../domain/schedule.dart';
import 'common.dart';
import 'derived.dart';
import 'icons.dart';
import 'group_picker.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'settings_group.dart';
import 'sheet.dart';
import 'theme.dart';
import 'type_settings.dart';

class JournalPage extends StatelessWidget {
  const JournalPage({super.key});

  String _detail(TeachClass x, Journal journal) {
    final log = journal.of(x.subject, x.group);
    final roster = journal.roster(x.group);
    final stats = classStats(log, roster);
    return [
      if (roster.isNotEmpty && log.labs > 0) 'Сдано ${stats.labPercent}%',
      if (roster.isNotEmpty && log.visits.isNotEmpty) 'посещаемость ${stats.visitPercent}%',
      if (stats.finals > 0) 'итоги ${stats.finals} из ${stats.students}',
      if (roster.isEmpty || log.blank) x.kinds.map((k) => kindLabel[k]).nonNulls.join(', ').toLowerCase(),
    ].where((p) => p.isNotEmpty).join(' · ').cased;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.store.journal, app.store.prefs, app.teacherModel]),
      builder: (context, _) {
        final journal = app.store.journal.value;
        final teacher = app.store.prefs.value.activeTeacher;
        final classes = teachClasses(teacher.isEmpty ? const [] : app.teacherModel.value?.pkg.lessons ?? const [], journal);
        final groups = {for (final x in classes) x.group};
        return PageScaffold(
          title: 'Журнал',
          actions: [Tap(label: 'Добавить группу', onTap: () => _showAddClass(context, app), child: SizedBox(width: 56, height: 56, child: Center(child: AppIcon('plus', size: 22, color: context.pal.text))))],
          children: [
            if (teacher.isEmpty) SettingsGroup(children: [SettingsRow(icon: 'teacher', title: 'Выбрать преподавателя', detail: 'Группы подставятся из расписания', onTap: () => showGroupSheet(context, app, teachers: true))]),
            if (classes.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: EmptyBox(icon: 'checklist', title: 'Групп пока нет', actionLabel: 'Добавить группу', onAction: () => _showAddClass(context, app))),
            for (final g in groups)
              SettingsGroup(title: g, top: 12, children: [
                for (final x in classes)
                  if (x.group == g)
                    SettingsRow(
                      title: x.subject,
                      detail: switch (_detail(x, journal)) { '' => null, final v => v },
                      onTap: () => context.open('class', {'subject': x.subject, 'group': g}),
                    ),
                SettingsRow(
                  title: 'Студенты',
                  onTap: () => context.open('roster', {'group': g}),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(journal.roster(g).isEmpty ? 'Добавить' : '${journal.roster(g).length}', style: T.caption.copyWith(color: journal.roster(g).isEmpty ? context.pal.link : context.pal.muted)),
                    const SizedBox(width: 6),
                    AppIcon('chevron', size: 18, color: context.pal.muted),
                  ]),
                ),
              ]),
          ],
        );
      },
    );
  }
}

Future<void> _showAddClass(BuildContext context, AppController app) async {
  final added = await showAppSheet<(String, String)>(context, title: 'Новая группа', builder: (_) => const _AddClass());
  if (added == null || !context.mounted) return;
  final (group, subject) = added;
  app.store.setClass(subject, group, (log) => log.copyWith(added: true));
  context.open('class', {'subject': subject, 'group': group});
}

class _AddClass extends StatefulWidget {
  const _AddClass();

  @override
  State<_AddClass> createState() => _AddClassState();
}

class _AddClassState extends State<_AddClass> {
  final _group = TextEditingController();
  final _subject = TextEditingController();

  @override
  void dispose() {
    _group.dispose();
    _subject.dispose();
    super.dispose();
  }

  bool get _ready => _group.text.trim().isNotEmpty && _subject.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) => Column(children: [
        SheetField(controller: _group, hint: 'Группа', autofocus: true, onChanged: () => setState(() {})),
        const SizedBox(height: 8),
        SheetField(controller: _subject, hint: 'Предмет', onChanged: () => setState(() {})),
        const SizedBox(height: 16),
        SheetButton(label: 'Добавить', enabled: _ready, onTap: () => Navigator.of(context).pop((_group.text.trim(), _subject.text.trim()))),
      ]);
}
