import 'package:flutter/material.dart';

import '../data/app_controller.dart';
import '../data/schedule_model.dart';
import '../data/specs.dart';
import '../domain/compare.dart';
import '../domain/directory.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/subject_card.dart';
import '../domain/time_utils.dart';
import 'attendance_page.dart';
import 'common.dart';
import 'derived.dart';
import 'group_picker.dart';
import 'icons.dart';
import 'plan_page.dart';
import 'scope.dart';
import 'session_page.dart' show SheetField;
import 'settings_group.dart';
import 'sheet.dart';
import 'subjects_page.dart';
import 'theme.dart';
import 'widgets.dart';

typedef ScheduleRef = ({String name, bool teacher});

Future<ScheduleRef?> pickSchedule(BuildContext context, {required String title}) {
  final controller = context.app;
  return showAppSheet<ScheduleRef>(context, title: title, tall: true, builder: (_) => _PickBody(controller: controller));
}

class _PickBody extends StatefulWidget {
  const _PickBody({required this.controller});
  final AppController controller;

  @override
  State<_PickBody> createState() => _PickBodyState();
}

class _PickBodyState extends State<_PickBody> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.controller;
    final prefs = app.store.prefs.value;
    final q = _query.text.trim().toLowerCase();
    Widget row(String name, bool teacher) => SheetRow(title: teacher ? fullTeacherName(name, app.names) : name, trailing: const SizedBox.shrink(), onTap: () => Navigator.of(context).pop((name: name, teacher: teacher)));
    final groups = q.isEmpty ? {if (app.store.selection.value.group.isNotEmpty) app.store.selection.value.group, ...prefs.savedGroups}.toList() : [for (final g in filterGroups(app.groups.value, q)) g.code];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SheetField(controller: _query, hint: 'Группа или преподаватель', onChanged: () => setState(() {})),
      const SizedBox(height: 12),
      if (groups.isNotEmpty) SheetGroup(label: 'Группы', children: [for (final g in groups) row(g, false)]),
      if (q.isEmpty && prefs.savedTeachers.isNotEmpty) SheetGroup(label: 'Преподаватели', children: [for (final t in prefs.savedTeachers) row(t, true)]),
      if (q.length >= 2)
        ResourceView<List<TeacherHit>>(
          resource: app.hub.watch(teachersSpec()),
          builder: (context, all) {
            final hits = [for (final t in all) if ('${t.name} ${fullTeacherName(t.name, app.names)}'.toLowerCase().contains(q)) t.name];
            return hits.isEmpty ? const SizedBox.shrink() : SheetGroup(label: 'Преподаватели', children: [for (final t in hits.take(30)) row(t, true)]);
          },
        ),
    ]);
  }
}

class ComparePage extends StatefulWidget {
  const ComparePage({super.key, this.left, this.right});
  final String? left;
  final String? right;

  @override
  State<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends State<ComparePage> {
  late ScheduleRef? _left = _initial(widget.left ?? context.app.store.selection.value.group);
  late ScheduleRef? _right = _initial(widget.right ?? context.app.store.prefs.value.savedGroups.where((g) => g != _left?.name).firstOrNull ?? '');
  late DateTime _monday = startOfIsoWeek(context.app.clock.value.today);

  ScheduleRef? _initial(String name) => name.isEmpty ? null : (name: name, teacher: false);

  Future<void> _pick(bool left) async {
    final picked = await pickSchedule(context, title: left ? 'Первое расписание' : 'Второе расписание');
    if (picked == null || !mounted) return;
    setState(() => left ? _left = picked : _right = picked);
  }

  Widget _resolve(ScheduleRef? ref, Widget Function(ScheduleModel? model) builder) {
    final app = context.app;
    if (ref == null) return builder(null);
    if (ref.teacher) return ResourceView<List<SharedLesson>>(resource: app.hub.watch(teacherScheduleSpec(ref.name)), builder: (_, data) => builder(app.teacherModelOf(ref.name, data)));
    if (ref.name == app.store.selection.value.group && app.model.value != null) return builder(app.model.value);
    return ResourceView<GroupPackage>(resource: app.hub.watch(packageSpec(ref.name)), builder: (_, pkg) => builder(app.modelOf(pkg)));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final c = context.pal;
    Widget choice(ScheduleRef? ref, bool left) => MenuRow(
          icon: ref?.teacher == true ? 'teacher' : 'people',
          title: ref == null ? 'Выбрать расписание' : (ref.teacher ? fullTeacherName(ref.name, app.names) : ref.name),
          onTap: () => _pick(left),
        );
    return PageScaffold(title: 'Сравнение', children: [
      RowsCard(children: [choice(_left, true), choice(_right, false)]),
      if (_left != null && _right != null) ...[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Tap(label: 'Предыдущая неделя', onTap: () => setState(() => _monday = addDays(_monday, -7)), child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('chevronLeft', size: 20, color: c.text)))),
            Expanded(child: Text('${formatDayDate(_monday)} – ${formatDayDate(addDays(_monday, 6))}', textAlign: TextAlign.center, style: T.subject.copyWith(color: c.text))),
            Tap(label: 'Следующая неделя', onTap: () => setState(() => _monday = addDays(_monday, 7)), child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon('chevron', size: 20, color: c.text)))),
          ]),
        ),
        _resolve(_left, (left) => _resolve(_right, (right) => left == null || right == null ? const SizedBox.shrink() : _week(context, left, right))),
      ],
    ]);
  }

  Widget _week(BuildContext context, ScheduleModel left, ScheduleModel right) {
    final c = context.pal;
    final days = [
      for (var i = 0; i < 7; i++)
        if (addDays(_monday, i) case final date) compareDay(date, left.items(date), right.items(date), bellsForDay(left.pkg.bells ?? defaultBells, isoDay(date))),
    ];
    final busy = [for (final d in days) if (d.left != null || d.right != null) d];
    if (busy.isEmpty) return EmptyBox(title: dayOff(left.pkg, _monday) ?? 'На этой неделе пар нет');
    Widget line(String name, TimeSpan? span) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body.copyWith(color: c.text))),
            const SizedBox(width: 8),
            Text(span == null ? 'пар нет' : spanLabel(span), style: T.body.copyWith(color: span == null ? c.muted : c.text)),
          ]),
        );
    return Column(children: [
      for (final d in busy)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dayNames[isoDay(d.date)]}, ${formatDayDate(d.date)}', style: T.subject.copyWith(color: c.text)),
              line(left.pkg.code, d.left),
              line(right.pkg.code, d.right),
              if (d.free.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text('Оба свободны', style: T.microSemi.copyWith(color: c.muted)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in d.free)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: c.tint, borderRadius: rounded(10)),
                      child: Text(spanLabel(s), style: T.captionSemi.copyWith(color: c.link)),
                    ),
                ]),
              ],
            ]),
          ),
        ),
    ]);
  }
}

typedef SubjectLesson = ({DateTime date, DayLesson lesson});

List<SubjectLesson> subjectLessons(ScheduleModel model, String subject, DateTime from, {int days = 160}) => [
      for (var i = 0; i < days; i++)
        if (addDays(from, i) case final date)
          for (final it in model.items(date))
            if (it.lesson.subject == subject) (date: date, lesson: it),
    ];

class SubjectPage extends StatelessWidget {
  const SubjectPage({super.key, required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ListenableBuilder(
      listenable: Listenable.merge([app.model, app.store.notes, app.store.deadlines, app.store.subjects, app.clock]),
      builder: (context, _) {
        final c = context.pal;
        final model = app.model.value;
        final now = app.clock.value;
        final sel = app.store.selection.value;
        final lessons = model == null ? const <SubjectLesson>[] : [for (final x in subjectLessons(model, name, now.today)) if (x.date.isAfter(now.today) || x.lesson.bell.endMinutes > now.minute) x];
        final byKind = <String, int>{};
        for (final x in lessons) {
          byKind[x.lesson.lesson.kind] = (byKind[x.lesson.lesson.kind] ?? 0) + 1;
        }
        final teachers = {for (final l in model?.pkg.lessons ?? const <Lesson>[]) if (l.subject == name) for (final t in l.teachers) t.name};
        final notes = [for (final n in app.store.notes.value) if (n.subject == name) n];
        final deadlines = [for (final d in app.store.deadlines.value) if (!d.done && d.subject == name) d];
        return PageScaffold(title: 'Предмет', children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 10), child: Text(name, style: T.lessonTitle.copyWith(color: c.text))),
          RowsCard(children: [
            MenuRow(icon: 'exam', title: 'Подготовка к экзамену', onTap: () => context.open('exam', {'subject': name})),
            MenuRow(icon: 'gradebook', title: 'Оценки', onTap: () => context.open('gradebook')),
            MenuRow(icon: 'check', title: 'Пропуски', onTap: () => showMissesSheet(context, name)),
            MenuRow(icon: 'knowledge', title: 'Книги и методички', onTap: () => context.open('books', {'subject': name})),
            MenuRow(icon: 'pencil', title: 'Имя, цвет и лабораторные', detail: cardOf(app.store.subjects.value, name).labsTotal > 0 ? 'Сдано ${cardOf(app.store.subjects.value, name).labsDone} из ${cardOf(app.store.subjects.value, name).labsTotal}' : null, onTap: () => showSubjectSheet(context, name)),
          ]),
          if (teachers.isNotEmpty) ...[
            const SectionLabel('Преподаватели'),
            RowsCard(children: [for (final t in teachers) MenuRow(icon: 'teacher', title: fullTeacherName(t, app.names), onTap: () => context.open('teacher', {'name': t}))]),
          ],
          SubjectPlanBlock(subject: name),
          if (deadlines.isNotEmpty) ...[
            const SectionLabel('Дедлайны'),
            SettingsGroup(top: 0, children: [for (final d in deadlines) SettingsRow(icon: 'deadline', title: d.title, detail: parseYmd(d.due) == null ? null : formatDayDate(parseYmd(d.due)!), onTap: () => context.open('deadlines'))]),
          ],
          if (notes.isNotEmpty) ...[
            const SectionLabel('Заметки'),
            SettingsGroup(top: 0, children: [for (final n in notes) SettingsRow(icon: 'note', title: n.title.isNotEmpty ? n.title : n.text.split('\n').first, onTap: () => context.open('note', {'id': n.id}))]),
          ],
          SectionLabel(byKind.isEmpty ? 'Впереди' : 'Впереди · ${byKind.entries.map((e) => '${kindLabel[e.key]?.toLowerCase()} ${e.value}').join(', ')}'),
          if (lessons.isEmpty)
            const EmptyBox(icon: 'schedule', title: 'Занятий больше нет')
          else
            SettingsGroup(top: 0, children: [
              for (final x in lessons.take(40))
                SettingsRow(
                  title: '${dayShort[isoDay(x.date)]}, ${formatDayDate(x.date)}, ${shortTime(x.lesson.bell.start)}',
                  detail: [kindLabel[x.lesson.lesson.kind] ?? '', if (roomsLabel(x.lesson.lesson) != noRoomLabel) 'ауд. ${roomsLabel(x.lesson.lesson)}'].join(' · '),
                  onTap: () => context.open('lesson', {'date': ymd(x.date), 'group': sel.group, 'sub': '${sel.subgroup}', 'slot': '0', 'key': x.lesson.key}),
                ),
            ]),
        ]);
      },
    );
  }
}
