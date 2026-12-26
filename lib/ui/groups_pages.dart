import 'package:flutter/material.dart';

import '../data/loader.dart';
import '../data/specs.dart';
import '../data/session_items.dart';
import '../domain/directory.dart';
import '../domain/schedule.dart';
import '../domain/time_utils.dart';
import 'common.dart';
import 'derived.dart';
import 'group_picker.dart';
import 'not_found.dart';
import 'saved_list.dart';
import 'saved_schedules.dart';
import 'scope.dart';
import 'session_page.dart';
import 'settings_group.dart';
import 'share_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

bool isMaster(String code) => RegExp(r'м-\d').hasMatch(code);

String courseLabel(GroupInfo g) => isMaster(g.code) ? 'Магистратура' : '${g.course ?? 0} курс';

class GroupsPage extends StatefulWidget {
  const GroupsPage({super.key});

  @override
  State<GroupsPage> createState() => _GroupsPageState();
}

class _GroupsPageState extends State<GroupsPage> {
  final TextEditingController _search = TextEditingController();
  int _tab = 0;
  String? _course;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openGroup(String code) async {
    final app = context.app;
    if (app.store.selection.value.group.isNotEmpty) {
      await context.open('group', {'group': code});
      return;
    }
    try {
      await app.chooseGroup(code);
    } catch (_) {
      return;
    }
    if (mounted) showToast(context, 'Группа $code выбрана');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return PageScaffold(
      title: 'Мои расписания',
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([app.model, app.teacherModel, app.store.selection, app.store.prefs, app.store.own, app.clock]),
          builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_current(context), ..._saved(context)]),
        ),
        const SectionLabel('Все расписания'),
        SegmentedPill(options: const ['Группы', 'Преподаватели'], value: _tab, onChanged: (i) => setState(() => _tab = i), height: 36),
        const VGap(8),
        SearchBox(controller: _search, hint: _tab == 0 ? 'Найти группу' : 'Фамилия преподавателя'),
        const VGap(8),
        ListenableBuilder(
          listenable: Listenable.merge([_search, app.store.selection, app.store.prefs, app.groups]),
          builder: (context, _) => _tab == 0 ? _groups(context) : _teachers(context),
        ),
      ],
    );
  }

  Widget _current(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final sel = app.store.selection.value;
    final teacher = app.store.prefs.value.activeTeacher;
    final model = sourceModel(context);
    if (model == null) return const SizedBox.shrink();
    final now = app.clock.value;
    final exam = upcomingSession(model, now.today, now.minute).where((x) => x.lesson.lesson.kind != 'consultation').firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SurfaceCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(teacher.isEmpty ? sel.group : fullTeacherName(teacher, app.names), style: T.lessonTitle.copyWith(color: c.text)),
          const SizedBox(height: 2),
          Text(nowLine(model, now.today, now.minute), style: T.caption.copyWith(color: c.muted)),
          if (exam != null) ...[
            const SizedBox(height: 14),
            Tap(
              label: 'Ближайший экзамен, ${exam.lesson.lesson.subject}',
              onTap: () => context.open('exam', {'subject': exam.lesson.lesson.subject}),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(daysLeftLabel(now.today, exam.date), style: T.heading.copyWith(color: c.link)),
                Text(exam.lesson.lesson.subject, style: T.subject.copyWith(color: c.text)),
                Text('${kindLabel[exam.lesson.lesson.kind]} · ${sessionWhen(exam)}', style: T.caption.copyWith(color: c.muted)),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          if (teacher.isEmpty)
            SegmentedPill(options: const ['Вся группа', '1 подгруппа', '2 подгруппа'], value: sel.subgroup, onChanged: app.chooseSubgroup, height: 34)
          else if (sel.group.isNotEmpty)
            PrimaryButton(label: 'Вернуться к ${sel.group}', onTap: () => app.showTeacherMode(false)),
        ]),
      ),
      SettingsGroup(children: [
        SettingsRow(icon: 'schedule', title: 'Открыть расписание', onTap: () => context.openTab(1)),
        SettingsRow(icon: 'session', title: 'Сессия', onTap: () => context.open('session')),
        SettingsRow(icon: 'plus', title: 'Свои занятия', detail: app.store.own.value.isEmpty ? null : '${app.store.own.value.length}', onTap: () => context.open('own-lessons')),
        SettingsRow(icon: 'swap', title: 'Сравнить расписания', onTap: () => context.open('compare')),
        SettingsRow(icon: 'share', title: 'Поделиться', onTap: () => showShareSheet(context, model: model, day: now.today)),
      ]),
    ]);
  }

  List<Widget> _saved(BuildContext context) {
    final items = context.app.store.prefs.value.saved;
    return items.isEmpty ? const [] : [const SectionLabel('Сохранённые'), SavedList(items: items)];
  }

  Widget _groups(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final all = app.groups.value;
    final saved = app.store.prefs.value.savedGroups;
    final own = app.store.selection.value.group;
    final courses = {for (final g in all) courseLabel(g)}.toList()..sort();
    final mine = all.where((g) => g.code == own).map(courseLabel).firstOrNull;
    final course = _course ?? mine ?? courses.firstOrNull ?? '';
    final searching = _search.text.trim().isNotEmpty;
    final list = searching ? filterGroups(all, _search.text) : [for (final g in all) if (courseLabel(g) == course) g];
    return Column(children: [
      if (!searching && courses.length > 1) ...[ChipRow(options: courses, value: course, onChanged: (v) => setState(() => _course = v)), const VGap(8)],
      if (list.isEmpty)
        const NothingFound(hint: '')
      else
        RowsCard(children: [
          for (final g in list)
            ScheduleRow(
              icon: 'people',
              title: g.code,
              detail: searching ? Text(courseLabel(g), style: T.micro.copyWith(color: c.muted)) : null,
              current: g.code == own,
              saved: saved.contains(g.code),
              onStar: () => toggleSavedGroup(app, g.code),
              onTap: () => _openGroup(g.code),
            ),
        ]),
    ]);
  }

  Widget _teachers(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    final q = _search.text.trim().toLowerCase();
    return ResourceView<List<TeacherHit>>(
      resource: app.hub.watch(teachersSpec()),
      builder: (context, all) {
        final rows = [for (final t in all) if ('${t.name} ${fullTeacherName(t.name, app.names)}'.toLowerCase().contains(q)) t];
        if (rows.isEmpty) return const NothingFound(icon: 'teacher', hint: '');
        return LimitedRows(
          key: ValueKey(q),
          count: rows.length,
          row: (i) => ScheduleRow(
            icon: 'teacher',
            title: fullTeacherName(rows[i].name, app.names),
            detail: Text(pluralLessons(rows[i].lessons), style: T.micro.copyWith(color: c.muted)),
            saved: app.store.prefs.value.savedTeachers.contains(rows[i].name),
            onStar: () => toggleSavedTeacher(app, rows[i].name),
            onTap: () => context.open('teacher', {'name': rows[i].name}),
          ),
        );
      },
    );
  }
}
